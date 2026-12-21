import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/gemin_theme.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import '../categories/categories_screen.dart';
import '../favorites/favorites_screen.dart';
import '../home/home_screen.dart';
import '../recent/recent_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import 'app_sections.dart';

/// Portrait-first phone shell with a touch-friendly bottom navigation bar.
///
/// Destinations follow the hosted UI flags: Search and Favorites are hidden
/// when the remote configuration disables them.
class PhoneShell extends StatefulWidget {
  const PhoneShell({super.key});

  @override
  State<PhoneShell> createState() => _PhoneShellState();
}

class _PhoneShellState extends State<PhoneShell> {
  AppSection _section = AppSection.home;

  Widget _screenFor(AppSection section) {
    return switch (section) {
      AppSection.home => const HomeScreen(isTv: false),
      AppSection.categories => const CategoriesScreen(isTv: false),
      AppSection.search => const SearchScreen(isTv: false),
      AppSection.favorites => const FavoritesScreen(isTv: false),
      AppSection.recent => const RecentScreen(isTv: false),
      AppSection.settings => const SettingsScreen(isTv: false),
    };
  }

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final ui = catalog.config.ui;
    final destinations = AppDestinations.forPhone(ui);
    final active = destinations.contains(_section)
        ? _section
        : AppSection.home;
    final activeIndex = destinations.indexOf(active);
    final accent = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: GeminColors.ink,
      body: GeminBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              if (catalog.hasPartialFailure)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SourceFailureBanner(
                    catalog: catalog,
                    isTv: false,
                    onRetry: () =>
                        refreshCatalogWithFeedback(context, catalogController),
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
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: GeminColors.ink,
          border: Border(
            top: BorderSide(
              color: GeminColors.outline.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: GeminColors.ink,
            indicatorColor: accent.withValues(alpha: 0.18),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            height: 68,
            labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((
              states,
            ) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? accent : GeminColors.muted,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 23,
                color: selected ? accent : GeminColors.muted,
              );
            }),
          ),
          child: NavigationBar(
            key: const ValueKey<String>('phone-navigation-bar'),
            selectedIndex: activeIndex < 0 ? 0 : activeIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            animationDuration: const Duration(milliseconds: 200),
            onDestinationSelected: (index) {
              if (index < 0 || index >= destinations.length) return;
              setState(() => _section = destinations[index]);
            },
            destinations: <Widget>[
              for (final destination in destinations)
                NavigationDestination(
                  key: ValueKey<String>('phone-nav-${destination.name}'),
                  icon: Icon(destination.icon),
                  selectedIcon: Icon(destination.selectedIcon),
                  label: destination.label,
                  tooltip: destination.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
