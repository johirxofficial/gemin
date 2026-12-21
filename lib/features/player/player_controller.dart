import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/models/channel.dart';
import '../../data/models/stream_type.dart';
import 'playback_engine.dart';

enum PlayerStatus { idle, loading, ready, error }

/// Playback orchestration for the fullscreen Live TV player.
///
/// Guarantees:
/// - the previous [PlaybackHandle] is detached and disposed before a new one is
///   opened, so channel switching never leaks a native player;
/// - only the most recent load may mutate state (obsolete responses ignored);
/// - every successful initialization records viewing activity through
///   [onChannelStarted];
/// - errors are safe, user-facing messages with no URLs or header values.
final class PlayerController extends ChangeNotifier {
  PlayerController({
    required this._engine,
    required List<Channel> channels,
    required int initialIndex,
    this.onChannelStarted,
  }) : assert(channels.isNotEmpty),
       _channels = List<Channel>.unmodifiable(channels),
       _index = initialIndex.clamp(0, channels.length - 1);

  final PlaybackEngine _engine;
  final List<Channel> _channels;
  final void Function(Channel channel)? onChannelStarted;

  int _index;
  PlayerStatus _status = PlayerStatus.idle;
  String? _error;
  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isCompleted = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _aspectRatio = 16 / 9;

  PlaybackHandle? _handle;
  int _loadToken = 0;
  bool _disposed = false;

  List<Channel> get channels => _channels;
  int get index => _index;
  Channel get currentChannel => _channels[_index];
  PlayerStatus get status => _status;
  String? get error => _error;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  bool get isCompleted => _isCompleted;
  Duration get position => _position;
  Duration get duration => _duration;
  double get aspectRatio => _aspectRatio;
  bool get hasMultipleChannels => _channels.length > 1;
  bool get isLoading => _status == PlayerStatus.loading || _status == PlayerStatus.idle;
  bool get hasError => _status == PlayerStatus.error;

  /// Seek UI is offered only for finite MP4 streams when a usable duration is
  /// reported. Live HLS/TS and other live-style containers stay non-seekable.
  bool get canSeek =>
      _status == PlayerStatus.ready &&
      currentChannel.streamType.isSeekable &&
      _duration > Duration.zero;

  /// Video surface for the active handle, or null while loading/errored.
  Widget? get videoView {
    final handle = _handle;
    if (handle == null || _status != PlayerStatus.ready) return null;
    return handle.buildView();
  }

  /// Starts (or restarts) playback for the initial channel.
  Future<void> start() => _load(_index);

  /// Tuner-style wrap-around channel zapping.
  Future<void> nextChannel() {
    if (!hasMultipleChannels) return Future<void>.value();
    return _load((_index + 1) % _channels.length);
  }

  Future<void> previousChannel() {
    if (!hasMultipleChannels) return Future<void>.value();
    return _load((_index - 1 + _channels.length) % _channels.length);
  }

  /// Loads [index] at a specific position, used by tests and channel zapping.
  Future<void> tuneToIndex(int index) {
    if (index < 0 || index >= _channels.length) return Future<void>.value();
    return _load(index);
  }

  Future<void> retry() => _load(_index);

  Future<void> togglePlayPause() async {
    final handle = _handle;
    if (handle == null || _status != PlayerStatus.ready) return;
    try {
      if (_isPlaying) {
        await handle.pause();
      } else {
        await handle.play();
      }
    } catch (_) {
      if (_disposed) return;
      _status = PlayerStatus.error;
      _error = _friendlyError();
      _isPlaying = false;
      _notify();
    }
  }

  Future<void> seekTo(Duration target) async {
    if (!canSeek) return;
    final handle = _handle;
    if (handle == null) return;
    final max = _duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > max ? max : target);
    try {
      await handle.seekTo(clamped);
    } catch (_) {
      // Seeking failure leaves playback running; do not tear down live UI.
    }
  }

  Future<void> seekBy(Duration delta) => seekTo(_position + delta);

  Future<void> _load(int index) async {
    if (_disposed) return;
    final token = ++_loadToken;
    _index = index;
    _status = PlayerStatus.loading;
    _error = null;
    _isPlaying = false;
    _isBuffering = false;
    _isCompleted = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _aspectRatio = 16 / 9;
    _notify();

    // Detach and dispose the old handle BEFORE opening the next channel.
    final previous = _handle;
    _handle = null;
    if (previous != null) {
      _detach(previous);
      await _safeDispose(previous);
    }
    if (_disposed || token != _loadToken) return;

    final channel = _channels[_index];
    PlaybackHandle? handle;
    try {
      handle = await _engine.open(
        PlaybackRequest(
          channelId: channel.id,
          uri: Uri.parse(channel.streamUrl),
          streamType: channel.streamType,
          headers: channel.streamHeaders,
        ),
      );
      if (_disposed || token != _loadToken) {
        await _safeDispose(handle);
        return;
      }

      _handle = handle;
      handle.snapshot.addListener(_onSnapshot);
      await handle.initialize();
      if (_disposed || token != _loadToken) {
        if (identical(_handle, handle)) {
          _handle = null;
          _detach(handle);
        }
        await _safeDispose(handle);
        return;
      }

      _applySnapshot(handle.snapshot.value);
      _status = PlayerStatus.ready;
      _notify();
      await handle.play();
      if (_disposed || token != _loadToken) return;
      onChannelStarted?.call(channel);
    } catch (_) {
      if (handle != null) {
        if (identical(_handle, handle)) {
          _handle = null;
        }
        _detach(handle);
        await _safeDispose(handle);
      }
      if (_disposed || token != _loadToken) return;
      _status = PlayerStatus.error;
      _error = _friendlyError();
      _isPlaying = false;
      _isBuffering = false;
      _notify();
    }
  }

  void _onSnapshot() {
    if (_disposed) return;
    final handle = _handle;
    if (handle == null) return;
    final value = handle.snapshot.value;
    _applySnapshot(value);
    if (value.hasError) {
      _status = PlayerStatus.error;
      _error = _friendlyError(streamType: currentChannel.streamType);
      _isPlaying = false;
    }
    _notify();
  }

  void _applySnapshot(PlaybackSnapshot value) {
    _isPlaying = value.isPlaying;
    _isBuffering = value.isBuffering;
    _isCompleted = value.isCompleted;
    _position = value.position;
    _duration = value.duration;
    _aspectRatio = value.aspectRatio;
  }

  String _friendlyError({StreamType? streamType}) {
    final label = (streamType ?? currentChannel.streamType).label;
    return 'Could not play this $label stream. The channel may be offline, '
        'geo-restricted, or need different request headers. Try again or '
        'zap to another channel.';
  }

  void _detach(PlaybackHandle handle) {
    handle.snapshot.removeListener(_onSnapshot);
  }

  Future<void> _safeDispose(PlaybackHandle handle) async {
    try {
      await handle.dispose();
    } catch (_) {
      // A failed native dispose must not block switching channels.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _loadToken++;
    final handle = _handle;
    _handle = null;
    if (handle != null) {
      _detach(handle);
      unawaited(_safeDispose(handle));
    }
    super.dispose();
  }
}
