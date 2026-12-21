import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/errors/exceptions.dart';
import 'package:gemin/core/network/api_headers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

void main() {
  testWidgets('shows branded startup while loading, then the phone shell',
      (tester) async {
    final gate = Completer<Map<String, dynamic>>();
    final responses = defaultFetcherResponses(
      extra: <String, Object>{
        testBootstrapUrl: () => gate.future,
      },
    );
    final harness = await pumpGeminApp(
      tester,
      isTv: false,
      responses: responses,
      settle: false,
    );

    expect(find.text('GEMIN'), findsOneWidget);
    expect(find.text('Live TV, in focus.'), findsOneWidget);
    expect(find.textContaining('never stores a cached'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('phone-navigation-bar')), findsNothing);

    // Let device detection finish while the remote fetch is still pending.
    await tester.pump();
    expect(find.text('GEMIN'), findsOneWidget);

    gate.complete(appJson());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('phone-navigation-bar')), findsOneWidget);
    expect(find.text('GEMIN'), findsNothing);
    expect(harness.fetcher.calls[testBootstrapUrl], 1);
  });

  testWidgets(
      'fatal startup failure explains what failed and retry loads fresh data',
      (tester) async {
    final responses = defaultFetcherResponses(
      extra: <String, Object>{
        testAlphaUrl: RemoteFetchException.http(503),
        testBetaUrl: RemoteFetchException.http(404),
      },
    );
    final harness = await pumpGeminApp(
      tester,
      isTv: false,
      responses: responses,
    );

    expect(find.text("Gemin couldn't load its channels"), findsOneWidget);
    expect(
      find.textContaining('None of the enabled channel sources could be loaded.'),
      findsOneWidget,
    );
    expect(find.text('What failed'), findsOneWidget);
    expect(find.textContaining('Alpha Source'), findsWidgets);
    expect(find.textContaining('Beta Source'), findsWidgets);
    expect(find.textContaining('HTTP 503'), findsOneWidget);
    expect(find.textContaining('HTTP 404'), findsOneWidget);
    expect(find.textContaining('super-secret'), findsNothing);
    // The documented bootstrap location is shown on the failure screen.
    expect(find.textContaining('examples/app.json'), findsOneWidget);

    // Repair the remote data and retry: a new fresh fetch replaces the error.
    harness.fetcher.responses[testAlphaUrl] = sourceJson(
      'alpha',
      <Map<String, dynamic>>[
        categoryJson('news', 'News', channels: <Map<String, dynamic>>[
          channelJson('recovered', 'Recovered News'),
        ]),
      ],
    );
    harness.fetcher.responses[testBetaUrl] = sourceJson(
      'beta',
      <Map<String, dynamic>>[],
    );

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text("Gemin couldn't load its channels"), findsNothing);
    expect(find.byKey(const ValueKey<String>('phone-navigation-bar')), findsOneWidget);
    expect(find.text('Recovered News'), findsWidgets);
    expect(harness.fetcher.calls[testBootstrapUrl], 2);
  });

  testWidgets('TV devices get the landscape TV shell with sidebar navigation',
      (tester) async {
    final harness = await pumpGeminApp(tester, isTv: true);

    expect(find.byKey(const ValueKey<String>('phone-navigation-bar')), findsNothing);
    for (final label in <String>[
      'Home',
      'Categories',
      'Search',
      'Favorites',
      'Recent',
      'Settings',
    ]) {
      expect(
        find.text(label),
        findsAtLeastNWidgets(1),
        reason: 'TV sidebar should offer $label',
      );
    }
    expect(find.text('Gemin 1.0.0 · TV'), findsOneWidget);
    expect(find.text('Alpha News 24'), findsWidgets);
    expect(find.text('Alpha Source'), findsWidgets);
    expect(harness.fetcher.calls[testBootstrapUrl], 1);
  });

  testWidgets('TV fatal startup error retries into the TV shell', (tester) async {
    final responses = defaultFetcherResponses(
      extra: <String, Object>{
        testAlphaUrl: RemoteFetchException.http(500),
        testBetaUrl: RemoteFetchException.http(500),
      },
    );
    final harness = await pumpGeminApp(
      tester,
      isTv: true,
      responses: responses,
    );

    expect(find.text("Gemin couldn't load its channels"), findsOneWidget);
    harness.fetcher.responses[testAlphaUrl] = sourceJson(
      'alpha',
      <Map<String, dynamic>>[],
    );
    harness.fetcher.responses[testBetaUrl] = sourceJson(
      'beta',
      <Map<String, dynamic>>[],
    );

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Gemin 1.0.0 · TV'), findsOneWidget);
    // An enabled-source catalog with no channels still opens the TV shell and
    // shows the guided empty state.
    expect(find.text('No channels available'), findsOneWidget);
  });

  testWidgets(
      'partial source failure keeps the usable catalog and names failed sources',
      (tester) async {
    final responses = defaultFetcherResponses(
      betaOverride: RemoteFetchException.http(503),
    );
    final harness = await pumpGeminApp(
      tester,
      isTv: true,
      responses: responses,
    );

    // The loaded Alpha catalog is usable.
    expect(find.text('Gemin 1.0.0 · TV'), findsOneWidget);
    expect(find.text('Alpha News 24'), findsWidgets);
    // Beta channels are absent while its source is failed.
    expect(find.text('Beta Sports Live'), findsNothing);

    expect(
      find.textContaining('1 of 2 sources failed (Beta Source)'),
      findsOneWidget,
    );
    expect(find.textContaining('Showing 1 loaded source'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('Source diagnostics')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.textContaining('Alpha Source')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.textContaining('Beta Source')),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('2 categories · 0 skipped items'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Failed')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.text('The server responded with HTTP 503.'),
      ),
      findsOneWidget,
    );
    // Diagnostics never expose stream URLs or configured headers.
    expect(find.textContaining('/live/channel.m3u8'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Source diagnostics'), findsNothing);

    // Repair Beta and retry from the warning banner.
    harness.fetcher.responses[testBetaUrl] = sourceJson(
      'beta',
      <Map<String, dynamic>>[
        categoryJson('sports', 'Sports', channels: <Map<String, dynamic>>[
          channelJson('beta-sports', 'Beta Sports Live'),
        ]),
      ],
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.textContaining('sources failed'), findsNothing);
    expect(harness.fetcher.calls[testBetaUrl], 2);
    expect(harness.fetcher.calls[testAlphaUrl], 2);
    // Beta's channel now exists in the fresh catalog.
    await tester.tap(find.text('Categories').first);
    await tester.pumpAndSettle();
    expect(find.text('Browse 4 live channels across 3 categories.'), findsOneWidget);
  });

  testWidgets('hosted UI flags hide phone destinations', (tester) async {
    final responses = defaultFetcherResponses(
      app: appJson(
        ui: <String, dynamic>{
          'show_search': false,
          'show_favorites': false,
        },
      ),
    );
    await pumpGeminApp(tester, isTv: false, responses: responses);

    final nav = find.byType(NavigationBar);
    expect(nav, findsOneWidget);
    expect(
      find.descendant(of: nav, matching: find.byType(NavigationDestination)),
      findsNWidgets(3),
    );
    expect(
      find.descendant(of: nav, matching: find.text('Search')),
      findsNothing,
    );
    expect(
      find.descendant(of: nav, matching: find.text('Favorites')),
      findsNothing,
    );
  });

  testWidgets('hosted UI flags hide TV sidebar destinations', (tester) async {
    final responses = defaultFetcherResponses(
      app: appJson(
        ui: <String, dynamic>{
          'show_search': false,
          'show_favorites': false,
          'show_recently_watched': false,
          'show_continue_watching': false,
          'show_featured': false,
        },
      ),
    );
    await pumpGeminApp(tester, isTv: true, responses: responses);

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Search'), findsNothing);
    expect(find.text('Favorites'), findsNothing);
    expect(find.text('Recent'), findsNothing);
    // Featured section is disabled by the hosted flag.
    expect(find.text('Featured Channels'), findsNothing);
    expect(find.text('All Channels'), findsOneWidget);
  });

  testWidgets('TV D-pad moves from sidebar into content, activates, and Back restores focus',
      (tester) async {
    await pumpGeminApp(tester, isTv: true);

    // Initial focus is the first sidebar entry.
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'gemin:tv:nav:home');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'gemin:tv:nav:categories',
    );

    // Select activates the focused sidebar entry.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(
      find.text('Browse 5 live channels across 3 categories.'),
      findsOneWidget,
    );

    // Right moves into the category grid.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    final cardFocus = FocusManager.instance.primaryFocus?.debugLabel ?? '';
    expect(cardFocus, startsWith('gemin:categories:cat:'));

    // Select opens the category channel list.
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.textContaining('live channels in this category'), findsOneWidget);

    // Back pops the category route and restores focus to the same card.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.text('Browse 5 live channels across 3 categories.'),
      findsOneWidget,
    );
    expect(FocusManager.instance.primaryFocus?.debugLabel, cardFocus);
  });

  testWidgets('remote accent color, app name, and tagline drive the theme and Home',
      (tester) async {
    final responses = defaultFetcherResponses(
      app: appJson(
        name: 'Gemin Newsroom',
        tagline: 'Headlines, always on.',
        ui: <String, dynamic>{'accent_color': '#5BD6C4'},
      ),
    );
    await pumpGeminApp(tester, isTv: false, responses: responses);

    expect(find.text('Gemin Newsroom'), findsWidgets);
    expect(find.text('Headlines, always on.'), findsOneWidget);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.colorScheme.primary, const Color(0xFF5BD6C4));
    expect(app.title, 'Gemin Newsroom');
    // The accent is applied to real widgets, not just the theme object.
    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).colorScheme.primary, const Color(0xFF5BD6C4));
    // Network identities remain the documented defaults.
    expect(NetworkIdentity.mediaUserAgent, contains('Android 11; Smart TV'));
    expect(NetworkIdentity.appUserAgent, 'davlink');
  });
}
