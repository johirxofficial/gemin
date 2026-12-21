import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/bootstrap_config.dart';
import '../../core/network/api_headers.dart';
import '../../core/theme/gemin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_config.dart';
import '../../data/models/catalog.dart';
import '../../data/models/channel.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/activity_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';
import '../categories/category_channels_screen.dart';
import '../shell/channel_launcher.dart';

/// Home for both phones and TV. Sections are driven by hosted UI flags and
/// data availability:
/// - Continue Watching (recently active live channels to tune back into);
/// - Recently Watched;
/// - Featured channels;
/// - Browse by category;
/// - All channels.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.isTv});

  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final prefs = context.watch<PreferencesController>();
    final activity = context.watch<ActivityController>();
    final ui = catalog.config.ui;
    final app = catalog.config.app;
    final limit = prefs.effectiveHistoryLimit(ui.historyLimit);
    final continueCap = limit < 10 ? limit : 10;

    final continueChannels = ui.showContinueWatching && activity.isLoaded
        ? activity.continueWatching(
            catalog,
            limit: continueCap,
            historyLimit: limit,
          )
        : const <Channel>[];
    final recentChannels =
        ui.showRecentlyWatched && activity.isLoaded
        ? activity.recentlyWatched(catalog, limit: limit)
        : const <Channel>[];
    final featured = ui.showFeatured
        ? catalog.featuredChannels
        : const <Channel>[];

    final sections = <Widget>[];
    final gap = SizedBox(height: isTv ? 24 : 18);

    void addChannelRail({
      required String eyebrow,
      required String title,
      required String subtitle,
      required List<Channel> channels,
      required String prefix,
      required IconData icon,
    }) {
      if (channels.isEmpty) return;
      sections.add(
        _HomeSectionHeader(
          eyebrow: eyebrow,
          title: title,
          subtitle: subtitle,
          count: channels.length,
          icon: icon,
          isTv: isTv,
        ),
      );
      sections.add(
        ChannelRail(
          channels: channels,
          isTv: isTv,
          memoryPrefix: prefix,
          isFavorite: prefs.isFavorite,
          showStreamBadges: prefs.showStreamBadges,
          onFavoriteToggle: isTv
              ? null
              : (channel) => prefs.toggleFavorite(channel.id),
          onPlay: (channel) => openChannelObject(
            context,
            channels: channels,
            channel: channel,
            isTv: isTv,
            restoreFocusKey: '$prefix:${channel.id}',
          ),
        ),
      );
      sections.add(gap);
    }

    addChannelRail(
      eyebrow: 'JUMP BACK IN',
      title: 'Continue Watching',
      subtitle: 'Live channels you watched recently — tune straight back in.',
      channels: continueChannels,
      prefix: 'home:continue',
      icon: Icons.play_circle_outline_rounded,
    );
    addChannelRail(
      eyebrow: 'YOUR HISTORY',
      title: 'Recently Watched',
      subtitle: activity.localRecordCount > 0
          ? '${activity.localRecordCount} channel${activity.localRecordCount == 1 ? '' : 's'} in local viewing history.'
          : 'Channels appear here after you start watching.',
      channels: recentChannels,
      prefix: 'home:recent',
      icon: Icons.history_rounded,
    );
    addChannelRail(
      eyebrow: 'EDITOR\'S PICK',
      title: 'Featured Channels',
      subtitle: 'Hand-picked live streams from the hosted lineup.',
      channels: featured,
      prefix: 'home:featured',
      icon: Icons.auto_awesome_rounded,
    );

    if (catalog.categories.isNotEmpty) {
      sections.add(
        _HomeSectionHeader(
          eyebrow: 'EXPLORE',
          title: 'Browse by Category',
          subtitle:
              '${catalog.categories.length} categor${catalog.categories.length == 1 ? 'y' : 'ies'} across ${catalog.loadedSources.length} loaded source${catalog.loadedSources.length == 1 ? '' : 's'}.',
          count: catalog.categories.length,
          icon: Icons.grid_view_rounded,
          isTv: isTv,
        ),
      );
      sections.add(
        CategoryRail(
          categories: catalog.categories,
          isTv: isTv,
          memoryPrefix: 'home:cat',
          onOpen: (category) => openGeminCategory(
            context,
            categoryKey: category.key,
            isTv: isTv,
            restoreFocusKey: 'home:cat:${category.key}',
          ),
        ),
      );
      sections.add(gap);
    }

    addChannelRail(
      eyebrow: 'THE FULL LINEUP',
      title: 'All Channels',
      subtitle:
          '${catalog.channels.length} live channel${catalog.channels.length == 1 ? '' : 's'} available right now.',
      channels: catalog.channels,
      prefix: 'home:all',
      icon: Icons.live_tv_rounded,
    );

    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: _HomeHero(
            catalog: catalog,
            ui: ui,
            app: app,
            isTv: isTv,
          ),
        ),
        if (catalog.channels.isEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: isTv ? 420 : 360,
              child: EmptyState(
                icon: Icons.tv_off_rounded,
                title: 'No channels available',
                message:
                    'The loaded sources did not provide any enabled channels. '
                    'Try refreshing, or check the hosted channel files.',
                isTv: isTv,
                actionLabel: 'Refresh now',
                onAction: () =>
                    refreshCatalogWithFeedback(context, catalogController),
                actionMemoryKey: 'home:empty-refresh',
              ),
            ),
          )
        else
          SliverList(delegate: SliverChildListDelegate(sections)),
        SliverToBoxAdapter(
          child: SizedBox(height: isTv ? 30 : 22),
        ),
      ],
    );
  }
}

class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.catalog,
    required this.ui,
    required this.app,
    required this.isTv,
  });

  final Catalog catalog;
  final UiConfig ui;
  final AppInfo app;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final side = horizontalPaddingFor(isTv);
    final tagline = app.tagline.isEmpty
        ? BootstrapConfig.brandTagline
        : app.tagline;
    final loaded = catalog.loadedSources.length;
    final total = catalog.sources.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        side,
        isTv ? 22 : 12,
        side,
        isTv ? 22 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _RemoteBrandMark(logoUrl: app.logoUrl, size: isTv ? 76 : 58),
              SizedBox(width: isTv ? 18 : 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (isTv ? text.displaySmall : text.headlineMedium)?.copyWith(
                            fontFamily: 'Sora',
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.8,
                            fontSize: isTv ? 42 : 29,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                        fontSize: isTv ? 18 : 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GeminRefreshButton(isTv: isTv, memoryKey: 'home:refresh'),
            ],
          ),
          if (app.description.isNotEmpty) ...<Widget>[
            SizedBox(height: isTv ? 14 : 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isTv ? 900 : 680),
              child: Text(
                app.description,
                style: text.bodyMedium?.copyWith(
                  fontSize: isTv ? 15.5 : 13.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
          SizedBox(height: isTv ? 16 : 13),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              GeminPill(
                label: '${catalog.channels.length} channels',
                icon: Icons.live_tv_rounded,
                color: accent,
              ),
              GeminPill(
                label: '${catalog.categories.length} categories',
                icon: Icons.grid_view_rounded,
                color: GeminColors.aqua,
              ),
              GeminPill(
                label: '$loaded/$total sources loaded',
                icon: Icons.dns_rounded,
                color: catalog.hasPartialFailure
                    ? GeminColors.warning
                    : GeminColors.muted,
              ),
              GeminPill(
                label: 'Updated ${formatClock(catalog.fetchedAt)}',
                icon: Icons.schedule_rounded,
                color: GeminColors.muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RemoteBrandMark extends StatelessWidget {
  const _RemoteBrandMark({required this.logoUrl, required this.size});

  final String? logoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = GeminMark(size: size);
    final url = logoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: Image.network(
        url,
        width: size,
        height: size,
        headers: ApiHeaders.image,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}

class _HomeSectionHeader extends StatelessWidget {
  const _HomeSectionHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.icon,
    required this.isTv,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final int count;
  final IconData icon;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPaddingFor(isTv),
        isTv ? 8 : 6,
        horizontalPaddingFor(isTv),
        isTv ? 12 : 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: isTv ? 42 : 36,
            height: isTv ? 42 : 36,
            margin: EdgeInsets.only(top: 2, right: isTv ? 14 : 10),
            decoration: BoxDecoration(
              color: GeminColors.surfaceHigh,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: GeminColors.outline.withValues(alpha: 0.6),
              ),
            ),
            child: Icon(icon, color: accent, size: isTv ? 22 : 19),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  eyebrow,
                  style: text.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    fontSize: isTv ? 11.5 : 10,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (isTv ? text.headlineSmall : text.titleLarge)?.copyWith(
                              fontFamily: 'Sora',
                              fontWeight: FontWeight.w700,
                              fontSize: isTv ? 25 : 20,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: GeminColors.surfaceHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$count',
                        style: text.labelSmall?.copyWith(
                          color: GeminColors.muted,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: GeminColors.muted,
                    fontSize: isTv ? 13.5 : 12,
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
