import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/data/models/channel.dart';
import 'package:gemin/data/models/stream_type.dart';
import 'package:gemin/features/player/player_controller.dart';

import 'support/fake_playback.dart';
import 'support/fixtures.dart';

List<Channel> threeChannels() => <Channel>[
  testChannel(
    'a',
    name: 'Alpha Live',
    headers: const <String, String>{
      'User-Agent': 'TestAgent/1.0',
      'Referer': 'https://ref.example/',
      'Cookie': 'session=demo',
    },
  ),
  testChannel(
    'b',
    name: 'Bravo Live',
    streamType: StreamType.mp4,
    streamUrl: 'https://streams.example.test/b.mp4',
  ),
  testChannel('c', name: 'Charlie Live'),
];

void main() {
  group('PlayerController', () {
    test('starts playback, passes request headers, and reports ready', () async {
      final engine = FakePlaybackEngine();
      final started = <String>[];
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
        onChannelStarted: (channel) => started.add(channel.id),
      );
      addTearDown(controller.dispose);

      expect(controller.status, PlayerStatus.idle);
      expect(controller.isLoading, isTrue);
      expect(controller.hasMultipleChannels, isTrue);

      await controller.start();

      expect(controller.status, PlayerStatus.ready);
      expect(controller.isPlaying, isTrue);
      expect(controller.isBuffering, isFalse);
      expect(controller.currentChannel.id, 'a');
      expect(controller.videoView, isNotNull);
      expect(started, <String>['a']);
      expect(engine.requests, hasLength(1));
      final request = engine.requests.single;
      expect(request.channelId, 'a');
      expect(request.uri, Uri.parse('https://streams.example.test/a.m3u8'));
      expect(request.streamType, StreamType.hls);
      expect(request.headers['User-Agent'], 'TestAgent/1.0');
      expect(request.headers['Referer'], 'https://ref.example/');
      expect(request.headers['Cookie'], 'session=demo');
      expect(engine.handles.single.playCalls, 1);
      expect(controller.canSeek, isFalse);
    });

    test('switching channels disposes the previous handle before opening next',
        () async {
      final engine = FakePlaybackEngine();
      final started = <String>[];
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
        onChannelStarted: (channel) => started.add(channel.id),
      );
      addTearDown(controller.dispose);

      await controller.start();
      await controller.nextChannel();
      expect(controller.currentChannel.id, 'b');
      expect(controller.status, PlayerStatus.ready);
      expect(controller.isPlaying, isTrue);
      expect(controller.canSeek, isTrue);
      expect(controller.duration, const Duration(minutes: 2));

      await controller.nextChannel();
      expect(controller.currentChannel.id, 'c');
      expect(controller.canSeek, isFalse);

      // Wrap-around zapping.
      await controller.nextChannel();
      expect(controller.currentChannel.id, 'a');
      await controller.previousChannel();
      expect(controller.currentChannel.id, 'c');
      await controller.tuneToIndex(1);
      expect(controller.currentChannel.id, 'b');

      expect(started, <String>['a', 'b', 'c', 'a', 'c', 'b']);
      expect(controller.isLoading, isFalse);

      // Each earlier handle was disposed exactly once, and before the next
      // open event. The active handle (b) is still alive.
      final handleA1 = engine.handles[0];
      final handleB1 = engine.handles[1];
      final handleC1 = engine.handles[2];
      final handleA2 = engine.handles[3];
      final handleC2 = engine.handles[4];
      final handleB2 = engine.handles[5];
      expect(handleA1.disposeCalls, 1);
      expect(handleB1.disposeCalls, 1);
      expect(handleC1.disposeCalls, 1);
      expect(handleA2.disposeCalls, 1);
      expect(handleC2.disposeCalls, 1);
      expect(handleB2.disposed, isFalse);
      expect(engine.handles.where((handle) => !handle.disposed), hasLength(1));

      expect(
        engine.events,
        <String>[
          'open:a',
          'dispose:a',
          'open:b',
          'dispose:b',
          'open:c',
          'dispose:c',
          'open:a',
          'dispose:a',
          'open:c',
          'dispose:c',
          'open:b',
        ],
      );
      // Only the active handle may still notify the controller.
      handleA1.emitError('old error');
      expect(controller.status, PlayerStatus.ready);
      expect(controller.error, isNull);
    });

    test('single-channel list keeps prev/next and invalid index as no-ops',
        () async {
      final engine = FakePlaybackEngine();
      final controller = PlayerController(
        engine: engine,
        channels: <Channel>[testChannel('solo')],
        initialIndex: 0,
      );
      addTearDown(controller.dispose);
      await controller.start();
      await controller.nextChannel();
      await controller.previousChannel();
      await controller.tuneToIndex(3);
      await controller.tuneToIndex(-1);
      expect(engine.requests, hasLength(1));
      expect(controller.hasMultipleChannels, isFalse);
      expect(controller.currentChannel.id, 'solo');
    });

    test('rapid channel changes ignore the obsolete in-flight initialization',
        () async {
      final engine = FakePlaybackEngine();
      final started = <String>[];
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
        onChannelStarted: (channel) => started.add(channel.id),
      );
      addTearDown(controller.dispose);

      final gateA = Completer<void>();
      engine.nextInitializeGate = gateA;
      final startA = controller.start();
      // Let _load(0) open handle A and block inside its initialize().
      await Future<void>.delayed(Duration.zero);
      expect(engine.handles, hasLength(1));
      expect(engine.handles[0].initializeCalls, 1);
      expect(controller.status, PlayerStatus.loading);

      final loadB = controller.nextChannel();
      await loadB;
      expect(controller.currentChannel.id, 'b');
      expect(controller.status, PlayerStatus.ready);
      expect(engine.handles[0].disposed, isTrue);
      expect(started, <String>['b']);

      // Now finish the obsolete A initialization.
      gateA.complete();
      await startA;

      expect(controller.currentChannel.id, 'b');
      expect(controller.status, PlayerStatus.ready);
      expect(engine.handles[0].disposeCalls, 1);
      expect(engine.handles[0].playCalls, 0);
      expect(engine.handles[1].disposed, isFalse);
      expect(started, <String>['b']);
      expect(controller.isPlaying, isTrue);
    });

    test('initialization failure becomes a safe error and retry recovers',
        () async {
      final engine = FakePlaybackEngine()..failNextInitialize = true;
      final started = <String>[];
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
        onChannelStarted: (channel) => started.add(channel.id),
      );
      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.status, PlayerStatus.error);
      expect(controller.hasError, isTrue);
      expect(controller.isPlaying, isFalse);
      expect(controller.videoView, isNull);
      expect(controller.canSeek, isFalse);
      expect(controller.error, contains('Could not play this HLS stream'));
      expect(controller.error, isNot(contains('streams.example.test')));
      expect(controller.error, isNot(contains('ref.example')));
      expect(controller.error, isNot(contains('session=demo')));
      expect(started, isEmpty);
      expect(engine.handles.single.disposed, isTrue);

      await controller.retry();
      expect(controller.status, PlayerStatus.ready);
      expect(controller.error, isNull);
      expect(engine.requests, hasLength(2));
      expect(engine.requests.last.channelId, 'a');
      expect(started, <String>['a']);
      expect(engine.handles.last.disposed, isFalse);
    });

    test('engine open failure becomes a safe error and retry recovers',
        () async {
      final engine = FakePlaybackEngine()..failNextOpen = true;
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 1,
      );
      addTearDown(controller.dispose);

      await controller.start();
      expect(controller.status, PlayerStatus.error);
      expect(controller.error, contains('Could not play this MP4 stream'));
      expect(controller.error, isNot(contains('Synthetic')));

      await controller.retry();
      expect(controller.status, PlayerStatus.ready);
      expect(controller.currentChannel.id, 'b');
      expect(controller.canSeek, isTrue);
    });

    test('mid-playback errors switch to error state, then retry replaces handle',
        () async {
      final engine = FakePlaybackEngine();
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
      );
      addTearDown(controller.dispose);
      await controller.start();
      final first = engine.handles.single;

      first.emitBuffering(true);
      expect(controller.isBuffering, isTrue);
      first.emitBuffering(false);
      expect(controller.isBuffering, isFalse);

      first.emitError('decoder exploded for https://secret.example/?token=abc');
      expect(controller.status, PlayerStatus.error);
      expect(controller.isPlaying, isFalse);
      expect(controller.error, isNot(contains('secret')));
      expect(controller.error, contains('Could not play this HLS stream'));

      await controller.retry();
      expect(controller.status, PlayerStatus.ready);
      expect(controller.error, isNull);
      expect(first.disposed, isTrue);
      expect(engine.handles, hasLength(2));
      expect(engine.handles.last.disposed, isFalse);
    });

    test('play/pause toggles through the active handle', () async {
      final engine = FakePlaybackEngine();
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
      );
      addTearDown(controller.dispose);

      // No-op before start.
      await controller.togglePlayPause();
      expect(engine.handles, isEmpty);

      await controller.start();
      final handle = engine.handles.single;
      await controller.togglePlayPause();
      expect(handle.pauseCalls, 1);
      expect(controller.isPlaying, isFalse);

      await controller.togglePlayPause();
      expect(handle.playCalls, 2);
      expect(controller.isPlaying, isTrue);

      handle.failPlay = true;
      await controller.togglePlayPause(); // pause works
      await controller.togglePlayPause(); // play throws
      expect(controller.status, PlayerStatus.error);
      expect(controller.isPlaying, isFalse);
      expect(controller.error, isNot(contains('Synthetic')));
    });

    test('seek controls exist only for finite MP4 with known duration',
        () async {
      final engine = FakePlaybackEngine();
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 1,
      );
      addTearDown(controller.dispose);
      await controller.start();
      final handle = engine.handles.single;
      expect(controller.canSeek, isTrue);
      expect(controller.duration, const Duration(minutes: 2));

      await controller.seekTo(const Duration(minutes: 5));
      expect(handle.seeks.last, const Duration(minutes: 2));

      handle.emitPosition(const Duration(seconds: 30));
      expect(controller.position, const Duration(seconds: 30));
      await controller.seekBy(const Duration(seconds: -10));
      expect(handle.seeks.last, const Duration(seconds: 20));

      await controller.seekTo(const Duration(seconds: -4));
      expect(handle.seeks.last, Duration.zero);

      // Switching to live HLS removes seek controls.
      await controller.nextChannel();
      expect(controller.currentChannel.id, 'c');
      expect(controller.canSeek, isFalse);
      final seeksBefore = engine.handles.last.seekCalls;
      await controller.seekTo(const Duration(seconds: 10));
      expect(engine.handles.last.seekCalls, seeksBefore);
    });

    test('live streams without finite duration never become seekable',
        () async {
      final engine = FakePlaybackEngine();
      final mp4 = testChannel(
        'vod',
        streamType: StreamType.mp4,
        streamUrl: 'https://streams.example.test/vod.mp4',
      );
      final controller = PlayerController(
        engine: engine,
        channels: <Channel>[mp4],
        initialIndex: 0,
      );
      addTearDown(controller.dispose);
      await controller.start();
      // Simulate a live-style MP4 with zero duration (e.g. event stream).
      engine.handles.single.emitDuration(Duration.zero);
      expect(controller.canSeek, isFalse);
    });

    test('dispose releases the active handle and ignores later events',
        () async {
      final engine = FakePlaybackEngine();
      final controller = PlayerController(
        engine: engine,
        channels: threeChannels(),
        initialIndex: 0,
      );
      await controller.start();
      final handle = engine.handles.single;

      controller.dispose();
      controller.dispose(); // idempotent
      expect(handle.disposeCalls, 1);
      expect(engine.events, <String>['open:a', 'dispose:a']);

      handle.emitError('late');
      await controller.nextChannel();
      await controller.start();
      expect(engine.requests, hasLength(1));
    });
  });
}
