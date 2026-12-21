import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/app.dart';
import 'package:gemin/core/device/device_mode_detector.dart';
import 'package:gemin/data/local/activity_store.dart';
import 'package:gemin/data/local/preferences_store.dart';
import 'package:gemin/data/repositories/catalog_repository.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

/// Wires GeminApp with in-memory network/storage/playback fakes.
final class GeminHarness {
  GeminHarness({
    required this.responses,
    required this.fetcher,
    required this.preferences,
    required this.activity,
    required this.playback,
    required this.app,
  });

  final Map<String, Object> responses;
  final MapJsonFetcher fetcher;
  final MemoryPreferencesStore preferences;
  final MemoryActivityStore activity;
  final FakePlaybackEngine playback;
  final Widget app;
}

GeminHarness makeHarness({
  required bool isTv,
  Map<String, Object>? responses,
  MemoryPreferencesStore? preferences,
  MemoryActivityStore? activity,
  FakePlaybackEngine? playback,
}) {
  final resolvedResponses = responses ?? defaultFetcherResponses();
  final fetcher = MapJsonFetcher(resolvedResponses);
  final resolvedPreferences = preferences ?? MemoryPreferencesStore();
  final resolvedActivity = activity ?? MemoryActivityStore();
  final resolvedPlayback = playback ?? FakePlaybackEngine();
  final repository = RemoteCatalogRepository(
    bootstrapUrl: Uri.parse(testBootstrapUrl),
    fetcher: fetcher,
    clock: () => DateTime.utc(2026, 12, 21, 10, 30),
  );
  final app = GeminApp(
    repository: repository,
    preferencesStore: resolvedPreferences,
    activityStore: resolvedActivity,
    playbackEngine: resolvedPlayback,
    deviceModeDetector: FixedDeviceModeDetector(television: isTv),
  );
  return GeminHarness(
    responses: resolvedResponses,
    fetcher: fetcher,
    preferences: resolvedPreferences,
    activity: resolvedActivity,
    playback: resolvedPlayback,
    app: app,
  );
}

/// Sizes the test surface in logical pixels for phone or TV layouts.
void setSurface(WidgetTester tester, Size logicalSize) {
  tester.view.physicalSize = logicalSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

const Size phoneSize = Size(412, 915);
const Size tvSize = Size(1280, 720);

/// Opens Gemin with a fresh in-memory catalog and waits for the shell.
Future<GeminHarness> pumpGeminApp(
  WidgetTester tester, {
  required bool isTv,
  Map<String, Object>? responses,
  MemoryPreferencesStore? preferences,
  MemoryActivityStore? activity,
  FakePlaybackEngine? playback,
  bool settle = true,
}) async {
  setSurface(tester, isTv ? tvSize : phoneSize);
  final harness = makeHarness(
    isTv: isTv,
    responses: responses,
    preferences: preferences,
    activity: activity,
    playback: playback,
  );
  await tester.pumpWidget(harness.app);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return harness;
}

/// Convenience to assert a channel card favorite/play button exists.
Finder cardText(String text) => find.text(text);

const String sampleMp4Url = 'https://streams.example.test/movies/feature.mp4';
