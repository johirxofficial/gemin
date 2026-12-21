import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/catalog.dart';
import '../../data/models/channel.dart';
import '../../core/theme/gemin_theme.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';
import '../shell/channel_launcher.dart';

/// Locally saved favorite channels, resolved against the fresh catalog.
///
/// Saved ids for channels that are currently unavailable stay on disk but are
/// hidden here until they return.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key, required this.isTv});

  final bool isTv;

  Future<void> _confirmClear(
    BuildContext context,
    PreferencesController prefs,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all favorites?'),
        content: const Text(
          'This removes every channel from your favorites on this device. '
          'You can add them again at any time.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Clear favorites',
              style: TextStyle(color: GeminColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await prefs.clearFavorites();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final prefs = context.watch<PreferencesController>();
    final favorites = resolveFavorites(catalog, prefs.favorites);
    final hidden = prefs.favoriteCount - favorites.length;
    final side = horizontalPaddingFor(isTv);

    return Column(
      children: <Widget>[
        GeminPageHeader(
          eyebrow: 'YOUR LIBRARY',
          title: 'Favorites',
          subtitle: favorites.isEmpty
              ? 'Star channels to keep them one tap away.'
              : '${favorites.length} favorite channel${favorites.length == 1 ? '' : 's'} ready to tune in.',
          isTv: isTv,
          trailing: favorites.isEmpty
              ? null
              : GeminButton(
                  label: 'Clear all',
                  icon: Icons.delete_sweep_rounded,
                  isTv: isTv,
                  primary: false,
                  compact: !isTv,
                  destructive: true,
                  memoryKey: 'favorites:clear',
                  onPressed: () => _confirmClear(context, prefs),
                ),
        ),
        Expanded(
          child: favorites.isEmpty
              ? _buildEmpty(context, prefs, catalog, hidden, side)
              : Column(
                  children: <Widget>[
                    if (hidden > 0)
                      Padding(
                        padding: EdgeInsets.fromLTRB(side, 0, side, 10),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 17,
                              color: GeminColors.muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '$hidden saved favorite${hidden == 1 ? ' is' : 's are'} '
                                'not in the current catalog and ${hidden == 1 ? 'is' : 'are'} '
                                'hidden for now.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: GeminColors.muted,
                                      fontSize: isTv ? 13.5 : 12,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: ChannelGrid(
                        channels: favorites,
                        isTv: isTv,
                        memoryPrefix: 'favorites',
                        isFavorite: prefs.isFavorite,
                        showStreamBadges: prefs.showStreamBadges,
                        onFavoriteToggle: isTv
                            ? null
                            : (channel) => prefs.toggleFavorite(channel.id),
                        onPlay: (channel) => openChannelObject(
                          context,
                          channels: favorites,
                          channel: channel,
                          isTv: isTv,
                          restoreFocusKey: 'favorites:${channel.id}',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEmpty(
    BuildContext context,
    PreferencesController prefs,
    Catalog catalog,
    int hidden,
    double side,
  ) {
    if (hidden > 0) {
      // Every saved favorite is currently unavailable in the fresh catalog.
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: EmptyState(
          icon: Icons.favorite_border_rounded,
          title: 'Your favorites are unavailable right now',
          message:
              '$hidden saved channel${hidden == 1 ? '' : 's'} could not be found in the current catalog. '
              'They stay saved on this device and will reappear when their source returns.',
          isTv: isTv,
          actionLabel: 'Refresh catalog',
          actionMemoryKey: 'favorites:refresh-empty',
          onAction: () =>
              refreshCatalogWithFeedback(context, context.read<CatalogController>()),
        ),
      );
    }
    return EmptyState(
      icon: Icons.favorite_border_rounded,
      title: 'No favorites yet',
      message: isTv
          ? 'Open any channel and press the heart button in the player controls to save it here.'
          : 'Tap the heart on a channel card, or use the heart button inside the player, to keep it here.',
      isTv: isTv,
    );
  }
}

/// Kept for callers that want the resolved list without provider wiring.
List<Channel> favoriteChannelsFor(Catalog catalog, Set<String> favoriteIds) =>
    resolveFavorites(catalog, favoriteIds);
