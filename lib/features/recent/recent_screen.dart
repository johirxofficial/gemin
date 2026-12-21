import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/gemin_theme.dart';
import '../../data/models/channel.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/activity_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';
import '../shell/channel_launcher.dart';

/// Local viewing history for live TV.
///
/// - Continue Watching: the most recently active live channels, ready to tune
///   back into. There is no VOD resume position — live streams always restart.
/// - Recently Watched: channels ordered by last watch time.
///
/// Entries are resolved against the freshly fetched catalog, so channels from
/// failed or changed sources stay hidden until they return. No remote data is
/// stored locally — only channel ids, timestamps, and watch counts.
class RecentScreen extends StatelessWidget {
  const RecentScreen({super.key, required this.isTv});

  final bool isTv;

  Future<void> _confirmClear(
    BuildContext context,
    ActivityController activity,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear viewing history?'),
        content: const Text(
          'This removes the local list of recently watched channels and '
          'Continue Watching on this device. Favorites are not affected.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Clear history',
              style: TextStyle(color: GeminColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await activity.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>().catalog;
    if (catalog == null) return const SizedBox.shrink();
    final prefs = context.watch<PreferencesController>();
    final activity = context.watch<ActivityController>();
    final ui = catalog.config.ui;
    final limit = prefs.effectiveHistoryLimit(ui.historyLimit);

    final showContinue = ui.showContinueWatching;
    final showRecent = ui.showRecentlyWatched || !showContinue;
    final continueChannels = showContinue && activity.isLoaded
        ? activity.continueWatching(
            catalog,
            limit: limit,
            historyLimit: limit,
          )
        : const <Channel>[];
    final recentChannels = showRecent && activity.isLoaded
        ? activity.recentlyWatched(catalog, limit: limit)
        : const <Channel>[];
    final unavailable = activity.isLoaded
        ? activity.unavailableCount(catalog)
        : 0;
    final hasAny = continueChannels.isNotEmpty || recentChannels.isNotEmpty;
    final side = horizontalPaddingFor(isTv);

    final slivers = <Widget>[
      SliverToBoxAdapter(
        child: GeminPageHeader(
          eyebrow: 'LOCAL VIEWING HISTORY',
          title: 'Recent',
          subtitle:
              'Live channels you watched on this device. History keeps up to '
              '$limit channel${limit == 1 ? '' : 's'} and is stored only on this device.',
          isTv: isTv,
          trailing: hasAny
              ? GeminButton(
                  label: 'Clear history',
                  icon: Icons.delete_outline_rounded,
                  isTv: isTv,
                  primary: false,
                  compact: !isTv,
                  destructive: true,
                  memoryKey: 'recent:clear',
                  onPressed: () => _confirmClear(context, activity),
                )
              : null,
        ),
      ),
    ];

    if (unavailable > 0) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 0, side, 12),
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
                    '$unavailable locally remembered channel${unavailable == 1 ? ' is' : 's are'} '
                    'not in the current catalog and ${unavailable == 1 ? 'is' : 'are'} hidden for now.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: GeminColors.muted,
                      fontSize: isTv ? 13.5 : 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!activity.isLoaded) {
      slivers.add(
        const SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
        ),
      );
    } else if (!hasAny) {
      slivers.add(
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.history_toggle_off_rounded,
            title: 'Nothing watched yet',
            message: isTv
                ? 'Start any live channel and it will show up here so you can jump back in with your remote.'
                : 'Start any live channel and it will appear here so you can jump straight back in.',
            isTv: isTv,
          ),
        ),
      );
    } else {
      if (showContinue && continueChannels.isNotEmpty) {
        slivers.addAll(
          _section(
            context: context,
            eyebrow: 'JUMP BACK IN',
            title: 'Continue Watching',
            subtitle:
                'Your recently active live channels. Tuning in starts the live stream fresh.',
            icon: Icons.play_circle_outline_rounded,
            channels: continueChannels,
            prefix: 'recent:continue',
            isTv: isTv,
            prefs: prefs,
          ),
        );
      }
      if (showRecent && recentChannels.isNotEmpty) {
        slivers.addAll(
          _section(
            context: context,
            eyebrow: 'YOUR HISTORY',
            title: 'Recently Watched',
            subtitle:
                'Ordered by when you last watched, with local watch counts.',
            icon: Icons.history_rounded,
            channels: recentChannels,
            prefix: 'recent:watched',
            isTv: isTv,
            prefs: prefs,
          ),
        );
      }
      slivers.add(
        SliverToBoxAdapter(child: SizedBox(height: isTv ? 36 : 24)),
      );
    }

    return CustomScrollView(slivers: slivers);
  }

  List<Widget> _section({
    required BuildContext context,
    required String eyebrow,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Channel> channels,
    required String prefix,
    required bool isTv,
    required PreferencesController prefs,
  }) {
    final side = horizontalPaddingFor(isTv);
    final gap = isTv ? 16.0 : 12.0;
    return <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            side,
            isTv ? 6 : 4,
            side,
            isTv ? 12 : 10,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: isTv ? 42 : 36,
                height: isTv ? 42 : 36,
                margin: EdgeInsets.only(right: isTv ? 14 : 10),
                decoration: BoxDecoration(
                  color: GeminColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: GeminColors.outline.withValues(alpha: 0.6),
                  ),
                ),
                child: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: isTv ? 22 : 19,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      eyebrow,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        fontSize: isTv ? 11.5 : 10,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style:
                          (isTv
                                  ? Theme.of(context).textTheme.headlineSmall
                                  : Theme.of(context).textTheme.titleLarge)
                              ?.copyWith(
                                fontFamily: 'Sora',
                                fontWeight: FontWeight.w700,
                                fontSize: isTv ? 25 : 20,
                              ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GeminColors.muted,
                        fontSize: isTv ? 13.5 : 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(side, 0, side, isTv ? 26 : 20),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: isTv ? 470 : 560,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: isTv ? 132 : 112,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final channel = channels[index];
              final record = activityRecordFor(context, channel.id);
              return ChannelCard(
                channel: channel,
                isTv: isTv,
                favorite: prefs.isFavorite(channel.id),
                showStreamBadge: prefs.showStreamBadges,
                onFavoriteToggle: isTv
                    ? null
                    : () => prefs.toggleFavorite(channel.id),
                onPlay: () => openChannelObject(
                  context,
                  channels: channels,
                  channel: channel,
                  isTv: isTv,
                  restoreFocusKey: '$prefix:${channel.id}',
                ),
                memoryKey: '$prefix:${channel.id}',
                showSource: false,
                lastWatchedAt: record?.lastWatchedAt,
              );
            },
            childCount: channels.length,
          ),
        ),
      ),
    ];
  }
}

/// Reads a channel's watch record for the "last watched" label, if any.
WatchRecordView? activityRecordFor(BuildContext context, String channelId) {
  final activity = context.read<ActivityController>();
  final record = activity.recordFor(channelId);
  if (record == null) return null;
  return WatchRecordView(
    lastWatchedAt: record.lastWatchedAt,
    watchCount: record.watchCount,
  );
}

/// Lightweight view model for local watch metadata shown on cards.
final class WatchRecordView {
  const WatchRecordView({required this.lastWatchedAt, required this.watchCount});

  final DateTime lastWatchedAt;
  final int watchCount;
}
