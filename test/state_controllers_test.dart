import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/errors/exceptions.dart';
import 'package:gemin/data/local/activity_store.dart';
import 'package:gemin/data/local/preferences_store.dart';
import 'package:gemin/data/models/catalog.dart';
import 'package:gemin/data/models/channel.dart';
import 'package:gemin/data/repositories/catalog_repository.dart';
import 'package:gemin/state/activity_controller.dart';
import 'package:gemin/state/catalog_controller.dart';
import 'package:gemin/state/preferences_controller.dart';

import 'support/fixtures.dart';

final class ControlledRepository implements CatalogRepository {
  final List<Completer<Catalog>> pending = <Completer<Catalog>>[];
  final List<void Function(String message)?> progressCallbacks =
      <void Function(String message)?>[];
  int loadCalls = 0;
  bool closed = false;

  @override
  Future<Catalog> loadCatalog({
    void Function(String message)? onProgress,
  }) {
    loadCalls++;
    progressCallbacks.add(onProgress);
    final completer = Completer<Catalog>();
    pending.add(completer);
    return completer.future;
  }

  @override
  void close() => closed = true;
}

final class ThrowingPreferencesStore implements PreferencesStore {
  @override
  Future<LocalPreferences> load() async => throw StateError('corrupt');

  @override
  Future<void> saveFavorites(Set<String> favoriteIds) async =>
      throw StateError('disk full');

  @override
  Future<void> saveHistoryLimitOverride(int? value) async =>
      throw StateError('disk full');

  @override
  Future<void> saveShowStreamBadges(bool value) async =>
      throw StateError('disk full');
}

final class ThrowingActivityStore implements ActivityStore {
  @override
  Future<void> clear() async => throw StateError('disk full');

  @override
  Future<void> close() async {}

  @override
  Future<List<WatchRecord>> loadAll() async => throw StateError('corrupt');

  @override
  Future<void> save(WatchRecord record) async => throw StateError('disk full');
}

void main() {
  group('CatalogController', () {
    test('loads fresh, reports progress, and reaches ready', () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);
      var notifications = 0;
      controller.addListener(() => notifications++);

      final future = controller.load();
      expect(controller.status, CatalogStatus.loading);
      expect(controller.isBusy, isTrue);
      expect(controller.isRefreshing, isFalse);
      expect(controller.progressMessage, isNotEmpty);
      expect(repo.loadCalls, 1);

      repo.progressCallbacks.single!('Loading 2 channel sources…');
      expect(controller.progressMessage, 'Loading 2 channel sources…');

      final catalog = testCatalog();
      repo.pending.single.complete(catalog);
      expect(await future, isTrue);
      expect(controller.status, CatalogStatus.ready);
      expect(controller.catalog, same(catalog));
      expect(controller.isBusy, isFalse);
      expect(controller.isRefreshing, isFalse);
      expect(controller.error, isNull);
      expect(controller.refreshError, isNull);
      expect(notifications, greaterThan(2));
    });

    test('ignores duplicate loads while one is in flight', () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);

      final first = controller.load();
      expect(await controller.load(), isFalse);
      expect(await controller.load(), isFalse);
      expect(repo.loadCalls, 1);

      repo.pending.single.complete(testCatalog());
      expect(await first, isTrue);
      expect(controller.isBusy, isFalse);

      final second = controller.load();
      expect(repo.loadCalls, 2);
      expect(controller.isRefreshing, isTrue);
      expect(controller.status, CatalogStatus.ready);
      expect(controller.catalog, isNotNull);
      repo.pending.last.complete(testCatalog(includeBeta: true));
      expect(await second, isTrue);
      expect(controller.catalog!.sources, hasLength(2));
    });

    test('ignores obsolete progress callbacks after the load completes',
        () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);
      final future = controller.load();
      final staleProgress = repo.progressCallbacks.single!;
      repo.pending.single.complete(testCatalog());
      await future;

      final previousMessage = controller.progressMessage;
      var notified = false;
      controller.addListener(() => notified = true);
      staleProgress('Stale progress from old request');
      expect(controller.progressMessage, previousMessage);
      expect(notified, isFalse);
    });

    test('fatal failure sets error with details; retry can recover', () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);

      final failing = controller.load();
      repo.pending.single.completeError(
        const CatalogLoadException(
          'None of the enabled channel sources could be loaded.',
          details: <String>['Alpha Source: HTTP 503'],
        ),
      );
      expect(await failing, isFalse);
      expect(controller.status, CatalogStatus.error);
      expect(controller.catalog, isNull);
      expect(controller.error, contains('None of the enabled'));
      expect(controller.errorDetails, <String>['Alpha Source: HTTP 503']);
      expect(controller.isBusy, isFalse);

      final retry = controller.load();
      expect(controller.status, CatalogStatus.loading);
      expect(controller.error, isNull);
      expect(controller.errorDetails, isEmpty);
      repo.pending.last.complete(testCatalog());
      expect(await retry, isTrue);
      expect(controller.status, CatalogStatus.ready);
      expect(controller.error, isNull);
    });

    test('unexpected exceptions become a generic safe fatal error', () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);
      final future = controller.load();
      repo.pending.single.completeError(StateError('secret internals'));
      expect(await future, isFalse);
      expect(controller.status, CatalogStatus.error);
      expect(controller.error, isNot(contains('secret internals')));
    });

    test('refresh failure keeps the session catalog and surfaces refreshError',
        () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);
      final initial = testCatalog();
      final first = controller.load();
      repo.pending.single.complete(initial);
      await first;

      final refresh = controller.load();
      repo.pending.last.completeError(
        const CatalogLoadException('Could not load app.json. The request timed out.'),
      );
      expect(await refresh, isFalse);
      expect(controller.status, CatalogStatus.ready);
      expect(controller.catalog, same(initial));
      expect(controller.refreshError, contains('timed out'));
      expect(controller.isBusy, isFalse);
      expect(controller.isRefreshing, isFalse);

      var notified = 0;
      controller.addListener(() => notified++);
      controller.clearRefreshError();
      expect(controller.refreshError, isNull);
      expect(notified, 1);
    });

    test('dispose closes the repository and ignores late completions', () async {
      final repo = ControlledRepository();
      final controller = CatalogController(repository: repo);
      final future = controller.load();
      controller.dispose();
      expect(repo.closed, isTrue);
      repo.pending.single.complete(testCatalog());
      expect(await future, isFalse);
      expect(controller.catalog, isNull);
      expect(await controller.load(), isFalse);
      expect(repo.loadCalls, 1);
    });
  });

  group('PreferencesController', () {
    test('loads favorites and preferences from local storage', () async {
      final store = MemoryPreferencesStore(
        const LocalPreferences(
          favorites: <String>{'alpha-news', 'beta-sports'},
          historyLimitOverride: 35,
          showStreamBadges: false,
        ),
      );
      final prefs = PreferencesController(store: store);
      await prefs.load();
      expect(prefs.isLoaded, isTrue);
      expect(prefs.favoriteCount, 2);
      expect(prefs.isFavorite('alpha-news'), isTrue);
      expect(prefs.isFavorite('missing'), isFalse);
      expect(prefs.historyLimitOverride, 35);
      expect(prefs.showStreamBadges, isFalse);
      expect(prefs.effectiveHistoryLimit(20), 35);
      expect(prefs.effectiveHistoryLimit(50), 35);
    });

    test('uses hosted default when no override exists and clamps limits', () async {
      final prefs = PreferencesController(store: MemoryPreferencesStore());
      await prefs.load();
      expect(prefs.historyLimitOverride, isNull);
      expect(prefs.effectiveHistoryLimit(20), 20);
      expect(prefs.effectiveHistoryLimit(0), 1);
      expect(prefs.effectiveHistoryLimit(1000), 100);
    });

    test('toggles favorites and persists them', () async {
      final store = MemoryPreferencesStore();
      final prefs = PreferencesController(store: store);
      await prefs.load();

      await prefs.toggleFavorite('alpha-news');
      expect(prefs.isFavorite('alpha-news'), isTrue);
      expect((await store.load()).favorites, <String>{'alpha-news'});

      await prefs.toggleFavorite('beta-sports');
      await prefs.toggleFavorite('alpha-news');
      expect(prefs.isFavorite('alpha-news'), isFalse);
      expect((await store.load()).favorites, <String>{'beta-sports'});

      await prefs.clearFavorites();
      expect(prefs.favoriteCount, 0);
      expect((await store.load()).favorites, isEmpty);
    });

    test('sets, clamps, resets, and persists the history limit override',
        () async {
      final store = MemoryPreferencesStore();
      final prefs = PreferencesController(store: store);
      await prefs.load();

      await prefs.setHistoryLimit(value: 35, hostedDefault: 20);
      expect(prefs.historyLimitOverride, 35);
      expect((await store.load()).historyLimitOverride, 35);

      await prefs.setHistoryLimit(value: 500, hostedDefault: 20);
      expect(prefs.historyLimitOverride, 100);
      await prefs.setHistoryLimit(value: -3, hostedDefault: 20);
      expect(prefs.historyLimitOverride, 1);

      // Choosing the hosted default clears the local override.
      await prefs.setHistoryLimit(value: 20, hostedDefault: 20);
      expect(prefs.historyLimitOverride, isNull);
      expect((await store.load()).historyLimitOverride, isNull);

      await prefs.setHistoryLimit(value: 45, hostedDefault: 20);
      await prefs.resetHistoryLimit();
      expect(prefs.historyLimitOverride, isNull);
      expect((await store.load()).historyLimitOverride, isNull);
    });

    test('persists stream badge preference', () async {
      final store = MemoryPreferencesStore();
      final prefs = PreferencesController(store: store);
      await prefs.load();
      await prefs.setShowStreamBadges(false);
      expect(prefs.showStreamBadges, isFalse);
      expect((await store.load()).showStreamBadges, isFalse);
    });

    test('keeps in-memory state when local storage is corrupt or failing',
        () async {
      final prefs = PreferencesController(store: ThrowingPreferencesStore());
      await prefs.load();
      expect(prefs.isLoaded, isTrue);
      expect(prefs.favoriteCount, 0);
      expect(prefs.showStreamBadges, isTrue);

      await prefs.toggleFavorite('alpha-news');
      await prefs.setHistoryLimit(value: 30, hostedDefault: 20);
      await prefs.setShowStreamBadges(false);
      expect(prefs.isFavorite('alpha-news'), isTrue);
      expect(prefs.effectiveHistoryLimit(20), 30);
      expect(prefs.showStreamBadges, isFalse);
    });
  });

  group('ActivityController', () {
    test('loads, records, resolves against the fresh catalog newest first',
        () async {
      final store = MemoryActivityStore();
      final activity = ActivityController(store: store);
      await activity.load();
      expect(activity.isLoaded, isTrue);
      expect(activity.localRecordCount, 0);

      final catalog = testCatalog();
      final news = catalog.channelById('news-1')!;
      final movie = catalog.channelById('movie-1')!;

      await activity.recordWatch(news, at: DateTime.utc(2026, 12, 21, 9));
      await activity.recordWatch(movie, at: DateTime.utc(2026, 12, 21, 10));
      await activity.recordWatch(news, at: DateTime.utc(2026, 12, 21, 11));

      final record = activity.recordFor('news-1')!;
      expect(record.watchCount, 2);
      expect(record.firstWatchedAt, DateTime.utc(2026, 12, 21, 9));
      expect(record.lastWatchedAt, DateTime.utc(2026, 12, 21, 11));
      expect(
        activity.recordsByRecency.map((r) => r.channelId),
        <String>['news-1', 'movie-1'],
      );

      expect(
        activity.recentlyWatched(catalog, limit: 5).map((c) => c.id),
        <String>['news-1', 'movie-1'],
      );
      expect(
        activity.recentlyWatched(catalog, limit: 1).map((c) => c.id),
        <String>['news-1'],
      );
      expect(
        activity
            .continueWatching(catalog, limit: 10, historyLimit: 1)
            .map((c) => c.id),
        <String>['news-1'],
      );
      expect(
        activity
            .continueWatching(catalog, limit: 1, historyLimit: 10)
            .map((c) => c.id),
        <String>['news-1'],
      );
    });

    test('hides unavailable ids, counts them, and restores when they return',
        () async {
      final store = MemoryActivityStore();
      final activity = ActivityController(store: store);
      await activity.load();
      await activity.recordWatch(testChannel('news-1'));
      await activity.recordWatch(testChannel('gone-1'));

      final catalog = testCatalog();
      expect(activity.localRecordCount, 2);
      expect(activity.unavailableCount(catalog), 1);
      expect(
        activity.recentlyWatched(catalog, limit: 10).map((c) => c.id),
        <String>['news-1'],
      );

      final expanded = testCatalog(
        channels: <Channel>[
          ...catalog.channels,
          testChannel('gone-1', name: 'Back Again'),
        ],
      );
      expect(activity.unavailableCount(expanded), 0);
      expect(
        activity.recentlyWatched(expanded, limit: 10).map((c) => c.id),
        containsAll(<String>['news-1', 'gone-1']),
      );

      await activity.clear();
      expect(activity.localRecordCount, 0);
      expect(await store.loadAll(), isEmpty);
    });

    test('corrupt or failing activity storage never blocks the session',
        () async {
      final activity = ActivityController(store: ThrowingActivityStore());
      await activity.load();
      expect(activity.isLoaded, isTrue);
      expect(activity.localRecordCount, 0);

      await activity.recordWatch(testChannel('news-1'));
      expect(activity.localRecordCount, 1);
      expect(activity.recordFor('news-1')!.watchCount, 1);
      await activity.clear();
      expect(activity.localRecordCount, 0);
    });

    test('WatchRecord maps round-trip using only id and timestamps', () {
      final record = WatchRecord(
        channelId: 'news-1',
        firstWatchedAt: DateTime.utc(2026, 12, 20, 8),
        lastWatchedAt: DateTime.utc(2026, 12, 21, 9, 30),
        watchCount: 4,
      );
      final map = record.toMap();
      expect(map.keys.toSet(), <String>{
        'channel_id',
        'first_watched_at',
        'last_watched_at',
        'watch_count',
      });
      final restored = WatchRecord.tryFromMap(map)!;
      expect(restored.channelId, 'news-1');
      expect(restored.watchCount, 4);
      expect(restored.firstWatchedAt, record.firstWatchedAt);
      expect(restored.lastWatchedAt, record.lastWatchedAt);
      expect(WatchRecord.tryFromMap(<String, dynamic>{'channel_id': 5}), isNull);
    });
  });
}
