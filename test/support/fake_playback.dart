import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:gemin/data/models/stream_type.dart';
import 'package:gemin/features/player/playback_engine.dart';

/// Deterministic playback handle with observable calls and controllable
/// initialization timing.
final class FakePlaybackHandle implements PlaybackHandle {
  FakePlaybackHandle(this.request, this.engine);

  final PlaybackRequest request;
  final FakePlaybackEngine engine;

  final ValueNotifier<PlaybackSnapshot> _snapshot =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());

  bool initialized = false;
  bool disposed = false;
  bool failInitialize = false;
  bool failPlay = false;
  int initializeCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int seekCalls = 0;
  int disposeCalls = 0;
  final List<Duration> seeks = <Duration>[];

  /// When set, [initialize] waits for this before finishing.
  Completer<void>? initializeGate;

  @override
  ValueListenable<PlaybackSnapshot> get snapshot => _snapshot;

  @override
  Widget buildView() => const SizedBox.shrink(key: ValueKey<String>('fake-video'));

  @override
  Future<void> initialize() async {
    initializeCalls++;
    final gate = initializeGate;
    if (gate != null) await gate.future;
    if (disposed) return;
    if (failInitialize) {
      _emit(errorDescription: 'Synthetic initialization failure');
      throw StateError('Synthetic initialization failure');
    }
    initialized = true;
    _emit(
      isInitialized: true,
      duration: request.streamType == StreamType.mp4
          ? const Duration(minutes: 2)
          : Duration.zero,
    );
  }

  @override
  Future<void> play() async {
    playCalls++;
    if (disposed) return;
    if (failPlay) throw StateError('Synthetic play failure');
    _emit(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    if (disposed) return;
    _emit(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration position) async {
    seekCalls++;
    seeks.add(position);
    if (disposed) return;
    _emit(position: position);
  }

  @override
  Future<void> dispose() async {
    if (disposed) return;
    disposeCalls++;
    disposed = true;
    engine.events.add('dispose:${request.channelId}');
    _snapshot.dispose();
  }

  void emitBuffering(bool value) => _emit(isBuffering: value);

  void emitPosition(Duration position, {bool? isPlaying}) =>
      _emit(position: position, isPlaying: isPlaying);

  void emitDuration(Duration duration) => _emit(duration: duration);

  void emitError(String? description) => _emit(errorDescription: description);

  void _emit({
    bool? isInitialized,
    bool? isPlaying,
    bool? isBuffering,
    bool? isCompleted,
    String? errorDescription,
    bool clearError = false,
    Duration? position,
    Duration? duration,
    double? aspectRatio,
  }) {
    if (disposed) return;
    final current = _snapshot.value;
    _snapshot.value = PlaybackSnapshot(
      isInitialized: isInitialized ?? current.isInitialized,
      isPlaying: isPlaying ?? current.isPlaying,
      isBuffering: isBuffering ?? current.isBuffering,
      isCompleted: isCompleted ?? current.isCompleted,
      errorDescription: clearError
          ? null
          : (errorDescription ?? current.errorDescription),
      position: position ?? current.position,
      duration: duration ?? current.duration,
      aspectRatio: aspectRatio ?? current.aspectRatio,
    );
  }
}

/// Fake [PlaybackEngine] recording the exact open/dispose ordering.
final class FakePlaybackEngine implements PlaybackEngine {
  final List<PlaybackRequest> requests = <PlaybackRequest>[];
  final List<FakePlaybackHandle> handles = <FakePlaybackHandle>[];
  final List<String> events = <String>[];
  bool failNextOpen = false;
  bool failNextInitialize = false;

  /// Gate applied to the next created handle's [initialize] call.
  Completer<void>? nextInitializeGate;

  @override
  Future<PlaybackHandle> open(PlaybackRequest request) async {
    requests.add(request);
    if (failNextOpen) {
      failNextOpen = false;
      events.add('openFailed:${request.channelId}');
      throw StateError('Synthetic open failure');
    }
    events.add('open:${request.channelId}');
    final handle = FakePlaybackHandle(request, this);
    if (failNextInitialize) {
      failNextInitialize = false;
      handle.failInitialize = true;
    }
    final gate = nextInitializeGate;
    if (gate != null) {
      nextInitializeGate = null;
      handle.initializeGate = gate;
    }
    handles.add(handle);
    return handle;
  }
}
