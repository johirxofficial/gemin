import 'package:material_ui/material_ui.dart';

import '../../data/models/app_config.dart';

/// Top-level destinations available in the shells.
enum AppSection { home, categories, search, favorites, recent, settings }

extension AppSectionX on AppSection {
  String get label => switch (this) {
    AppSection.home => 'Home',
    AppSection.categories => 'Categories',
    AppSection.search => 'Search',
    AppSection.favorites => 'Favorites',
    AppSection.recent => 'Recent',
    AppSection.settings => 'Settings',
  };

  IconData get icon => switch (this) {
    AppSection.home => Icons.home_rounded,
    AppSection.categories => Icons.grid_view_rounded,
    AppSection.search => Icons.search_rounded,
    AppSection.favorites => Icons.favorite_rounded,
    AppSection.recent => Icons.history_rounded,
    AppSection.settings => Icons.tune_rounded,
  };

  IconData get selectedIcon => switch (this) {
    AppSection.home => Icons.home_rounded,
    AppSection.categories => Icons.grid_view_rounded,
    AppSection.search => Icons.search_rounded,
    AppSection.favorites => Icons.favorite_rounded,
    AppSection.recent => Icons.history_rounded,
    AppSection.settings => Icons.tune_rounded,
  };
}

abstract final class AppDestinations {
  /// Phone bottom navigation: five touch-friendly destinations.
  static List<AppSection> forPhone(UiConfig ui) => <AppSection>[
    AppSection.home,
    AppSection.categories,
    if (ui.showSearch) AppSection.search,
    if (ui.showFavorites) AppSection.favorites,
    AppSection.settings,
  ];

  /// Android TV sidebar: adds a dedicated Recent screen when either viewing
  /// history feature is enabled by the hosted configuration.
  static List<AppSection> forTv(UiConfig ui) => <AppSection>[
    AppSection.home,
    AppSection.categories,
    if (ui.showSearch) AppSection.search,
    if (ui.showFavorites) AppSection.favorites,
    if (ui.showRecentlyWatched || ui.showContinueWatching) AppSection.recent,
    AppSection.settings,
  ];
}
