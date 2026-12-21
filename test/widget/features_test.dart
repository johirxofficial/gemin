import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/config/bootstrap_config.dart';
import 'package:gemin/data/models/stream_type.dart';
import 'package:gemin/features/search/search_screen.dart';
import 'package:gemin/shared/navigation/tv_focus.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

const ValueKey<String> _searchFieldKey = ValueKey<String>('phone-search-field');
const ValueKey<String> _seekSliderKey = ValueKey<String>('player-seek-slider');

Map<String, Object> _playerResponses() {
  return defaultFetcherResponses(
    categoriesAlpha: <Map<String, dynamic>>[
      categoryJson(
        'mix',
        'Mixed',
        sortOrder: 1,
        channels: <Map<String, dynamic>>[
          channelJson(
            'live-hls',
            'Live HLS',
            description: 'Always-on live headlines.',
            sortOrder: 10,
            featured: true,
            headers: <String, String>{
              'Referer': 'https://ref.example.test/watch',
              'Cookie': 'session=abc123',
              'Authorization': 'Bearer private-token-value',
            },
          ),
          channelJson(
            'vod-mp4',
            'VOD MP4',
            description: 'Finite movie stream.',
            sortOrder: 20,
            featured: true,
            streamType: 'mp4',
            streamUrl: 'https://streams.example.test/vod/movie.mp4',
            headers: <String, String>{'X-Channel-Token': 'token-42'},
          ),
        ],
      ),
    ],
    categoriesBeta: <Map<String, dynamic>>[],
  );
}

Future<void> _typeTvKey(
  WidgetTester tester,
  TvFocusMemory memory,
  String token,
) async {
  expect(
    memory.requestFocus('search:key:$token'),
    isTrue,
    reason: 'keyboard key $token should be focusable',
  );
  await tester.pump();
  expect(
    FocusManager.instance.primaryFocus?.debugLabel,
    'gemin:search:key:$token',
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.select);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'phone search is instant and local, favorites persist, and Recent tracks watched channels',
      (tester) async {
    final harness = await pumpGeminApp(tester, isTv: false);
    expect(harness.fetcher.calls.length, 3);
    expect(harness.fetcher.calls[testBootstrapUrl], 1);

    await tester.tap(find.byKey(const ValueKey<String>('phone-nav-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(_searchFieldKey), findsOneWidget);
    expect(find.text('Find something to watch'), findsOneWidget);

    // Match by name.
    await tester.enterText(find.byKey(_searchFieldKey), 'cinema');
    await tester.pump();
    expect(find.text('Alpha Cinema'), findsOneWidget);
    expect(find.text('1 channel found'), findsOneWidget);
    expect(find.text('Alpha News 24'), findsNothing);
    expect(find.text('Alpha World'), findsNothing);

    // Match by description only.
    await tester.enterText(find.byKey(_searchFieldKey), 'global affairs');
    await tester.pump();
    expect(find.text('Alpha World'), findsOneWidget);
    expect(find.text('Alpha Cinema'), findsNothing);

    // No network request is made for search.
    expect(harness.fetcher.calls.length, 3);
    expect(harness.fetcher.calls[testBootstrapUrl], 1);

    // No results state.
    await tester.enterText(find.byKey(_searchFieldKey), 'zzzz-nothing');
    await tester.pump();
    expect(find.textContaining('No channels match'), findsOneWidget);
    expect(find.text('Clear search'), findsOneWidget);

    // Favorite the matching channel from the result card.
    await tester.enterText(find.byKey(_searchFieldKey), 'global affairs');
    await tester.pump();
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    expect(
      (await harness.preferences.load()).favorites,
      contains('alpha-world'),
    );

    // Favorites destination resolves the locally saved id.
    await tester.tap(
      find.byKey(const ValueKey<String>('phone-nav-favorites')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha World'), findsOneWidget);
    expect(
      find.text('1 favorite channel ready to tune in.'),
      findsOneWidget,
    );

    // Clearing favorites asks for confirmation and persists the empty set.
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('Clear all favorites?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha World'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear favorites'));
    await tester.pumpAndSettle();
    expect(find.text('No favorites yet'), findsOneWidget);
    expect((await harness.preferences.load()).favorites, isEmpty);

    // Nothing watched yet: history rails are absent from Home.
    await tester.tap(find.byKey(const ValueKey<String>('phone-nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('Continue Watching'), findsNothing);
    expect(find.text('Recently Watched'), findsNothing);

    // Open a channel from Home; the player plays it and records local history.
    await tester.tap(find.text('Alpha News 24').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close player'), findsOneWidget);
    expect(harness.playback.requests.single.channelId, 'alpha-news');
    expect(find.byKey(_seekSliderKey), findsNothing);
    expect(find.text('Live HLS stream'), findsOneWidget);

    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close player'), findsNothing);
    expect(harness.playback.handles.single.disposed, isTrue);

    // Back on Home, the watched channel now appears in both history rails.
    expect(find.text('Continue Watching'), findsOneWidget);
    expect(find.text('Recently Watched'), findsOneWidget);
    expect(find.text('Alpha News 24'), findsWidgets);
    final records = await harness.activity.loadAll();
    expect(records.single.channelId, 'alpha-news');
    expect(records.single.watchCount, 1);
  });

  testWidgets('phone settings exposes local preferences and app info only',
      (tester) async {
    final harness = await pumpGeminApp(tester, isTv: false);

    await tester.tap(find.byKey(const ValueKey<String>('phone-nav-settings')));
    await tester.pumpAndSettle();

    expect(find.text('PLAYBACK & DISPLAY'), findsOneWidget);
    expect(find.text('Show stream format badges'), findsOneWidget);
    expect(find.textContaining('HLS (.m3u8) · MP4 · Raw .ts'), findsOneWidget);
    expect(find.textContaining('Request headers, tokens, and cookies'), findsOneWidget);
    expect(find.textContaining('johirxofficial'), findsWidgets);
    expect(find.textContaining(BootstrapConfig.configUrl), findsOneWidget);

    // Default history limit comes from hosted app.json.
    expect(
      tester
          .widget<Text>(
            find.byKey(
              const ValueKey<String>('settings:history-limit-value'),
            ),
          )
          .data,
      '20 channels',
    );

    // Toggle the stream badge preference on-device.
    await tester.tap(find.text('Show stream format badges'));
    await tester.pumpAndSettle();
    expect((await harness.preferences.load()).showStreamBadges, isFalse);

    // Adjust history depth and reset to the hosted default.
    await tester.tap(find.text('−5'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(
            find.byKey(
              const ValueKey<String>('settings:history-limit-value'),
            ),
          )
          .data,
      '15 channels',
    );
    expect((await harness.preferences.load()).historyLimitOverride, 15);
    await tester.tap(find.text('Use default'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(
            find.byKey(
              const ValueKey<String>('settings:history-limit-value'),
            ),
          )
          .data,
      '20 channels',
    );
    expect((await harness.preferences.load()).historyLimitOverride, isNull);
  });

  testWidgets(
      'TV remote drives Search: D-pad moves between keyboard keys and Select types',
      (tester) async {
    final harness = await pumpGeminApp(tester, isTv: true);

    // Home -> Categories -> Search in the sidebar.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:tv:nav:search',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.byKey(_searchFieldKey), findsNothing);
    expect(find.text('Find something to watch'), findsOneWidget);

    final memory = TvFocusMemoryScope.read(
      tester.element(find.byType(SearchScreen)),
    );
    expect(memory, isNotNull);

    // Focus key C, verify D-pad movement C -> V -> C, then Select types "c".
    expect(memory!.requestFocus('search:key:c'), isTrue);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:search:key:c',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:search:key:v',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:search:key:c',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('tv-search-query')))
          .data,
      'c',
    );

    for (final key in <String>['i', 'n', 'e', 'm', 'a']) {
      await _typeTvKey(tester, memory, key);
    }
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('tv-search-query')))
          .data,
      'cinema',
    );
    expect(find.text('1 channel found'), findsOneWidget);
    expect(find.text('Alpha Cinema'), findsOneWidget);
    expect(find.text('Alpha News 24'), findsNothing);

    // Backspace removes the last character; Clear empties the query.
    await _typeTvKey(tester, memory, 'backspace');
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey<String>('tv-search-query')))
          .data,
      'cinem',
    );
    await _typeTvKey(tester, memory, 'clear');
    expect(find.text('Find something to watch'), findsOneWidget);

    // Search stays local on TV as well.
    expect(harness.fetcher.calls.length, 3);
  });

  testWidgets(
      'TV player zaps channels with the remote, offers seek only for MP4, and Back restores card focus',
      (tester) async {
    final harness = await pumpGeminApp(
      tester,
      isTv: true,
      responses: _playerResponses(),
    );

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:tv:nav:home',
    );

    // Move focus from the sidebar into Home content, then to the first card.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    var focus = FocusManager.instance.primaryFocus?.debugLabel ?? '';
    if (focus == 'gemin:home:refresh') {
      // Home's refresh button can be the nearest item; ArrowDown enters rail.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      focus = FocusManager.instance.primaryFocus?.debugLabel ?? '';
    }
    if (focus == 'gemin:home:featured:vod-mp4') {
      // Directional focus enters the rail on the nearest card; step left to
      // the first channel so the zap order is deterministic.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
    }
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:home:featured:live-hls',
    );

    // Select starts the live HLS channel.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(harness.playback.requests.length, 1);
    final hlsRequest = harness.playback.requests.single;
    expect(hlsRequest.channelId, 'live-hls');
    expect(hlsRequest.streamType, StreamType.hls);
    expect(hlsRequest.uri.toString(), 'https://streams.example.test/live/channel.m3u8');
    expect(hlsRequest.headers['Referer'], 'https://ref.example.test/watch');
    expect(hlsRequest.headers['Cookie'], 'session=abc123');
    expect(hlsRequest.headers['Authorization'], 'Bearer private-token-value');
    expect(hlsRequest.headers['User-Agent'], contains('Android 11; Smart TV'));

    // Live HLS: LIVE pill, no seek control, play button focused.
    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('VOD'), findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:player:play',
    );
    final liveHandle = harness.playback.handles.single;
    expect(liveHandle.initialized, isTrue);

    // Play/pause from the remote Select on the focused play button.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(liveHandle.pauseCalls, 1);
    expect(liveHandle.snapshot.value.isPlaying, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(liveHandle.playCalls, 2);
    expect(liveHandle.snapshot.value.isPlaying, isTrue);

    // Move to Next and Select: previous handle is disposed before opening VOD.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:player:next',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    expect(harness.playback.requests.length, 2);
    final vodRequest = harness.playback.requests.last;
    expect(vodRequest.channelId, 'vod-mp4');
    expect(vodRequest.streamType, StreamType.mp4);
    expect(vodRequest.headers['X-Channel-Token'], 'token-42');
    expect(vodRequest.headers['User-Agent'], contains('Android 11; Smart TV'));
    expect(liveHandle.disposed, isTrue);
    expect(harness.playback.events, <String>[
      'open:live-hls',
      'dispose:live-hls',
      'open:vod-mp4',
    ]);

    // Finite MP4: VOD pill, progress bar visible, focus restored to play.
    expect(find.text('VOD'), findsOneWidget);
    expect(find.text('LIVE'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:player:play',
    );
    final vodHandle = harness.playback.handles.last;
    expect(vodHandle.initialized, isTrue);
    expect(vodHandle.snapshot.value.isPlaying, isTrue);

    // Emit progress so seek has room to move, then rewind 10 seconds.
    vodHandle.emitPosition(const Duration(seconds: 30));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:player:rewind',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(vodHandle.seekCalls, 1);
    expect(vodHandle.seeks.single, const Duration(seconds: 20));

    // Back exits the player and restores focus to the card that launched it.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(vodHandle.disposed, isTrue);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:home:featured:live-hls',
    );
    final records = await harness.activity.loadAll();
    expect(records.length, 2);
    expect(
      records.map((record) => record.channelId).toSet(),
      <String>{'live-hls', 'vod-mp4'},
    );
  });

  testWidgets(
      'phone player supports pause/play, MP4 seeking, channel zapping, favorites, and retry after error',
      (tester) async {
    final harness = await pumpGeminApp(
      tester,
      isTv: false,
      responses: _playerResponses(),
    );

    await tester.tap(find.text('VOD MP4').first);
    await tester.pumpAndSettle();
    expect(harness.playback.requests.single.channelId, 'vod-mp4');
    final first = harness.playback.handles.single;
    expect(first.initialized, isTrue);
    expect(first.playCalls, 1);

    // VOD MP4 shows finite seek UI.
    expect(find.text('VOD'), findsOneWidget);
    expect(find.byKey(_seekSliderKey), findsOneWidget);

    // Pause then play.
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(first.pauseCalls, 1);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(first.playCalls, 2);

    // Drag the seek bar to seek inside the finite duration.
    await tester.drag(find.byKey(_seekSliderKey), const Offset(70, 0));
    await tester.pumpAndSettle();
    expect(first.seekCalls, greaterThanOrEqualTo(1));
    expect(first.seeks.last, greaterThan(Duration.zero));

    // Favorite from the player overlay.
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(
      (await harness.preferences.load()).favorites,
      contains('vod-mp4'),
    );
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);

    // Next channel: the MP4 handle is disposed before the HLS handle opens.
    await tester.tap(find.byTooltip('Next channel'));
    await tester.pumpAndSettle();
    expect(harness.playback.requests.length, 2);
    expect(harness.playback.requests.last.channelId, 'live-hls');
    expect(first.disposed, isTrue);
    expect(harness.playback.events, <String>[
      'open:vod-mp4',
      'dispose:vod-mp4',
      'open:live-hls',
    ]);
    // Live HLS has no seek slider.
    expect(find.byKey(_seekSliderKey), findsNothing);
    expect(find.text('Live HLS stream'), findsOneWidget);
    expect(find.text('VOD'), findsNothing);

    // Previous channel returns to the MP4 stream.
    await tester.tap(find.byTooltip('Previous channel'));
    await tester.pumpAndSettle();
    expect(harness.playback.requests.length, 3);
    expect(harness.playback.requests.last.channelId, 'vod-mp4');
    expect(harness.playback.handles[1].disposed, isTrue);
    expect(find.byKey(_seekSliderKey), findsOneWidget);

    // Close disposes the active handle.
    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close player'), findsNothing);
    expect(harness.playback.handles.last.disposed, isTrue);

    // Reopen an MP4 channel with a failing initialization: the error state
    // offers Retry stream, and retry recovers into playback.
    harness.playback.failNextInitialize = true;
    await tester.tap(find.text('VOD MP4').first);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't play VOD MP4"), findsOneWidget);
    expect(find.text('Retry stream'), findsOneWidget);
    expect(find.byKey(_seekSliderKey), findsNothing);

    await tester.tap(find.text('Retry stream'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't play VOD MP4"), findsNothing);
    expect(find.byKey(_seekSliderKey), findsOneWidget);

    await tester.tap(find.byTooltip('Close player'));
    await tester.pumpAndSettle();
    expect(harness.playback.handles.last.disposed, isTrue);
  });
}
