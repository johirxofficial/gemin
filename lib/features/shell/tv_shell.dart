import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/bootstrap_config.dart';
import '../../core/theme/gemin_theme.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/navigation/tv_focus.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import '../categories/categories_screen.dart';
import '../favorites/favorites_screen.dart';
import '../home/home_screen.dart';
import '../recent/recent_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import 'app_sections.dart';

/// Android TV landscape shell: left sidebar navigation and a large content
/// area, fully operable with a D-pad remote.
///
/// Focus rules:
/// - the sidebar is the initial focus target, so pressing Right moves into
///   the active screen;
/// - each sidebar item remembers its focus node by `tv:nav:<section>`;
/// - the sidebar remains visible across sections so Back on a pushed route or
///   the player returns to the same section.
class TvShell extends StatefulWidget {
  const TvShell({super.key});

  @override
  State<TvShell> createState() => _TvShellState();
}

class _TvShellState extends State<TvShell> {
  AppSection _section = AppSection.home;

  Widget _screenFor(AppSection section) {
    return switch (section) {
      AppSection.home => const HomeScreen(isTv: true),
      AppSection.categories => const CategoriesScreen(isTv: true),
      AppSection.search => const SearchScreen(isTv: true),
      AppSection.favorites => const FavoritesScreen(isTv: true),
      AppSection.recent => const RecentScreen(isTv: true),
      AppSection.settings => const SettingsScreen(isTv: true),
    };
  }

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final app = catalog.config.app;
    final ui = catalog.config.ui;
    final destinations = AppDestinations.forTv(ui);
    final active = destinations.contains(_section)
        ? _section
        : AppSection.home;
    final activeIndex = destinations.indexOf(active);

    return Scaffold(
      backgroundColor: GeminColors.ink,
      body: GeminBackdrop(
        glowAlignment: const Alignment(-0.95, -0.85),
        child: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _TvSidebar(
                appName: app.name,
                tagline: app.tagline.isEmpty
                    ? BootstrapConfig.brandTagline
                    : app.tagline,
                destinations: destinations,
                active: active,
                onSelected: (section) => setState(() => _section = section),
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    if (catalog.hasPartialFailure)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: SourceFailureBanner(
                          catalog: catalog,
                          isTv: true,
                          onRetry: () => refreshCatalogWithFeedback(
                            context,
                            catalogController,
                          ),
                        ),
                      ),
                    Expanded(
                      child: IndexedStack(
                        index: activeIndex < 0 ? 0 : activeIndex,
                        children: <Widget>[
                          for (final destination in destinations)
                            _screenFor(destination),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TvSidebar extends StatelessWidget {
  const _TvSidebar({
    required this.appName,
    required this.tagline,
    required this.destinations,
    required this.active,
    required this.onSelected,
  });

  final String appName;
  final String tagline;
  final List<AppSection> destinations;
  final AppSection active;
  final ValueChanged<AppSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      width: 252,
      decoration: BoxDecoration(
        color: GeminColors.ink.withValues(alpha: 0.72),
        border: Border(
          right: BorderSide(
            color: GeminColors.outline.withValues(alpha: 0.45),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: GeminBrandLockup(
              name: appName,
              tagline: tagline,
              compact: false,
            ),
          ),
          const SizedBox(height: 30),
          Text(
            'BROWSE',
            style: text.labelSmall?.copyWith(
              color: GeminColors.muted,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 2),
              itemCount: destinations.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final section = destinations[index];
                return _TvSidebarItem(
                  section: section,
                  selected: section == active,
                  autofocus: index == 0 && active == AppSection.home,
                  onActivate: () => onSelected(section),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Gemin ${BootstrapConfig.clientVersion} · TV',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: GeminColors.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TvSidebarItem extends StatelessWidget {
  const _TvSidebarItem({
    required this.section,
    required this.selected,
    required this.autofocus,
    required this.onActivate,
  });

  final AppSection section;
  final bool selected;
  final bool autofocus;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TvFocusable(
      memoryKey: 'tv:nav:${section.name}',
      autofocus: autofocus,
      onActivate: onActivate,
      builder: (context, focused) {
        final foreground = focused
            ? GeminColors.ink
            : (selected ? accent : GeminColors.cream);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: focused
                ? accent
                : (selected
                      ? accent.withValues(alpha: 0.13)
                      : Colors.transparent),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: focused
                  ? GeminColors.cream
                  : (selected
                        ? accent.withValues(alpha: 0.45)
                        : Colors.transparent),
              width: focused ? 2.4 : 1,
            ),
            boxShadow: focused
                ? <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.42),
                      blurRadius: 20,
                      spreadRadius: 1,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? section.selectedIcon : section.icon,
                size: 23,
                color: foreground,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  section.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 16.5,
                    fontWeight: focused || selected
                        ? FontWeight.w800
                        : FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
              if (selected && !focused)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
