import 'source_config.dart';

/// Parsed and validated `app.json` configuration.
final class AppConfig {
  const AppConfig({
    required this.schemaVersion,
    required this.app,
    required this.ui,
    required this.playbackDefaultHeaders,
    required this.sources,
    required this.warnings,
  });

  final int schemaVersion;
  final AppInfo app;
  final UiConfig ui;

  /// Application-level default media headers (already excluding invalid
  /// entries). Source, category, and channel headers layer on top.
  final Map<String, String> playbackDefaultHeaders;

  /// All configured sources, sorted by `sort_order`, then name, then id.
  final List<SourceConfig> sources;

  /// Non-fatal issues such as skipped header entries.
  final List<String> warnings;

  /// Enabled sources in display order.
  List<SourceConfig> get enabledSources => List<SourceConfig>.unmodifiable(
    sources.where((source) => source.enabled).toList()
      ..sort(SourceConfig.compare),
  );
}

final class AppInfo {
  const AppInfo({
    required this.name,
    required this.tagline,
    required this.version,
    required this.description,
    required this.logoUrl,
  });

  final String name;
  final String tagline;
  final String version;
  final String description;
  final String? logoUrl;
}

final class UiConfig {
  const UiConfig({
    required this.theme,
    required this.accentColor,
    required this.showSearch,
    required this.showFavorites,
    required this.showRecentlyWatched,
    required this.showContinueWatching,
    required this.showFeatured,
    required this.historyLimit,
  });

  final String theme;

  /// Canonical `#RRGGBB` accent color.
  final String accentColor;
  final bool showSearch;
  final bool showFavorites;
  final bool showRecentlyWatched;
  final bool showContinueWatching;
  final bool showFeatured;
  final int historyLimit;

  /// How many recently active entries continue-watching displays.
  int get continueWatchingLimit =>
      historyLimit < 10 ? historyLimit : 10;
}
