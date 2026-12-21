import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import '../../data/models/stream_type.dart';

/// Immutable playback state consumed by [PlayerController] and tests.
@immutable
final class PlaybackSnapshot {
  const PlaybackSnapshot({
    this.isInitialized = false,
    this.isPlaying = false,
    this.isBuffering = false,
    this.isCompleted = false,
    this.errorDescription,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.aspectRatio = 16 / 9,
  });

  final bool isInitialized;
  final bool isPlaying;
  final bool isBuffering;
  final bool isCompleted;
  final String? errorDescription;
  final Duration position;
  final Duration duration;
  final double aspectRatio;

  bool get hasError => errorDescription != null;
}

/// Network request for one channel, including its resolved media headers.
///
/// [headers] is held in memory only. It is never logged, serialized, or saved.
final class PlaybackRequest {
  PlaybackRequest({
    required this.channelId,
    required this.uri,
    required this.streamType,
    required Map<String, String> headers,
  }) : headers = Map<String, String>.unmodifiable(headers);

  final String channelId;
  final Uri uri;
  final StreamType streamType;
  final Map<String, String> headers;
}

/// One initialized-capable playback instance. Implementations must make
/// [dispose] idempotent and must release native resources promptly.
abstract interface class PlaybackHandle {
  ValueListenable<PlaybackSnapshot> get snapshot;

  /// Renders the video surface for the fullscreen player.
  Widget buildView();

  Future<void> initialize();

  Future<void> play();

  Future<void> pause();

  Future<void> seekTo(Duration position);

  Future<void> dispose();
}

/// Factory boundary over `video_player`, enabling deterministic tests without
/// a physical device or platform channel.
abstract interface class PlaybackEngine {
  Future<PlaybackHandle> open(PlaybackRequest request);
}

/// Android ExoPlayer-backed engine using the `video_player` plugin.
///
/// Verified against video_player 2.14.1 / video_player_android 2.13.0:
/// - `networkUrl` forwards `httpHeaders` into Media3's
///   `DefaultHttpDataSource.Factory.setDefaultRequestProperties`.
/// - The plugin reads the exact `User-Agent` header key and passes it to
///   `setUserAgent`, so [StreamHeaders] always canonicalizes that key.
/// - `formatHint` explicitly selects HLS or DASH; other declared types leave
///   detection to ExoPlayer/Media3 (HLS, DASH, progressive MP4/TS/etc.).
final class VideoPlayerPlaybackEngine implements PlaybackEngine {
  const VideoPlayerPlaybackEngine();

  @override
  Future<PlaybackHandle> open(PlaybackRequest request) async {
    final controller = VideoPlayerController.networkUrl(
      request.uri,
      httpHeaders: Map<String, String>.of(request.headers),
      formatHint: _formatHintFor(request.streamType),
      videoPlayerOptions: VideoPlayerOptions(
        mixWithOthers: false,
        allowBackgroundPlayback: false,
      ),
    );
    return _VideoPlayerPlaybackHandle(controller);
  }

  static VideoFormat? _formatHintFor(StreamType type) {
    return switch (type) {
      StreamType.hls => VideoFormat.hls,
      StreamType.dash => VideoFormat.dash,
      _ => null,
    };
  }
}

final class _VideoPlayerPlaybackHandle implements PlaybackHandle {
  _VideoPlayerPlaybackHandle(this._controller) {
    _controller.addListener(_sync);
  }

  final VideoPlayerController _controller;
  final ValueNotifier<PlaybackSnapshot> _snapshot =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  bool _disposed = false;

  @override
  ValueListenable<PlaybackSnapshot> get snapshot => _snapshot;

  @override
  Widget buildView() => VideoPlayer(_controller);

  @override
  Future<void> initialize() async {
    await _controller.initialize();
    _sync();
  }

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> seekTo(Duration position) => _controller.seekTo(position);

  void _sync() {
    if (_disposed) return;
    final value = _controller.value;
    final height = value.size.height;
    final width = value.size.width;
    final aspect = height > 0 && width > 0
        ? (width / height).clamp(0.5, 3.5).toDouble()
        : 16 / 9;
    _snapshot.value = PlaybackSnapshot(
      isInitialized: value.isInitialized,
      isPlaying: value.isPlaying,
      isBuffering: value.isBuffering,
      isCompleted: value.isCompleted,
      errorDescription: value.errorDescription,
      position: value.position,
      duration: value.duration,
      aspectRatio: aspect,
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _controller.removeListener(_sync);
    _snapshot.dispose();
    await _controller.dispose();
  }
}
