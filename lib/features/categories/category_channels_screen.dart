import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/gemin_theme.dart';
import '../../data/models/channel_category.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/navigation/tv_focus.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';
import '../shell/channel_launcher.dart';

/// Pushes the category channel list and restores TV focus to the originating
/// category card after the user backs out.
Future<void> openGeminCategory(
  BuildContext context, {
  required String categoryKey,
  required bool isTv,
  String? restoreFocusKey,
}) async {
  final memory = TvFocusMemoryScope.read(context);
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => CategoryChannelsScreen(
        categoryKey: categoryKey,
        isTv: isTv,
      ),
    ),
  );
  if (!isTv || restoreFocusKey == null || memory == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    memory.requestFocus(restoreFocusKey);
  });
}

/// Channel list for one enabled category, rendered as an adaptive grid.
class CategoryChannelsScreen extends StatelessWidget {
  const CategoryChannelsScreen({
    super.key,
    required this.categoryKey,
    required this.isTv,
  });

  final String categoryKey;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>().catalog;
    final prefs = context.watch<PreferencesController>();
    final category = catalog?.categoriesByKey[categoryKey];
    if (catalog == null || category == null) {
      return Scaffold(
        backgroundColor: GeminColors.ink,
        body: GeminBackdrop(
          child: SafeArea(
            child: Column(
              children: <Widget>[
                GeminPageHeader(
                  title: 'Category unavailable',
                  isTv: isTv,
                  leading: GeminBackButton(
                    isTv: isTv,
                    autofocus: isTv,
                    memoryKey: 'category:back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(
                  child: EmptyState(
                    icon: Icons.category_outlined,
                    title: 'This category is no longer in the catalog',
                    message:
                        'The hosted configuration may have changed during a refresh. Go back and pick another category.',
                    isTv: isTv,
                    actionLabel: 'Go back',
                    onAction: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: GeminColors.ink,
      body: GeminBackdrop(
        glowAlignment: const Alignment(-0.85, -0.9),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              GeminPageHeader(
                eyebrow: '${category.sourceName} · CATEGORY',
                title: category.name,
                subtitle:
                    '${category.channels.length} live channel${category.channels.length == 1 ? '' : 's'} in this category',
                isTv: isTv,
                leading: GeminBackButton(
                  isTv: isTv,
                  autofocus: isTv && category.channels.isEmpty,
                  memoryKey: 'category:back',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
              Expanded(
                child: category.channels.isEmpty
                    ? EmptyState(
                        icon: Icons.tv_off_rounded,
                        title: 'No channels in this category',
                        message:
                            'Every channel here is disabled or unavailable right now. Refresh to check again.',
                        isTv: isTv,
                      )
                    : ChannelGrid(
                        channels: category.channels,
                        isTv: isTv,
                        memoryPrefix: 'category:${category.key}',
                        isFavorite: prefs.isFavorite,
                        showStreamBadges: prefs.showStreamBadges,
                        autofocusFirst: isTv,
                        onFavoriteToggle: isTv
                            ? null
                            : (channel) => prefs.toggleFavorite(channel.id),
                        onPlay: (channel) => openChannelObject(
                          context,
                          channels: category.channels,
                          channel: channel,
                          isTv: isTv,
                          restoreFocusKey:
                              'category:${category.key}:${channel.id}',
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small helper used by tests and previews to describe a category label.
String categoryDisplayLabel(ChannelCategory category) =>
    '${category.name} · ${category.channels.length}';
