import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_headers.dart';
import '../../core/theme/gemin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/catalog.dart';
import '../../data/models/channel.dart';
import '../../data/models/channel_category.dart';
import '../../data/models/source_config.dart';
import '../../state/catalog_controller.dart';
import '../branding/gemin_brand.dart';
import '../navigation/tv_focus.dart';

/// Refreshes the remote catalog and gives inline feedback if a session refresh
/// fails while an earlier fresh catalog is still on screen.
Future<void> refreshCatalogWithFeedback(
  BuildContext context,
  CatalogController controller,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final hadCatalog = controller.catalog != null;
  final ok = await controller.load();
  if (!context.mounted || ok) return;
  final message = controller.refreshError ?? controller.error;
  if (hadCatalog && message != null) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Refresh failed. $message'),
          duration: const Duration(seconds: 5),
        ),
      );
  }
}

/// Consistent screen padding: roomier on 10-foot TV layouts.
double horizontalPaddingFor(bool isTv) => isTv ? 36 : 20;

double pageMaxWidthFor(bool isTv) => isTv ? 1440 : 760;

/// Shared page heading with an eyebrow label, title, optional subtitle and
/// trailing controls (refresh, back).
class GeminPageHeader extends StatelessWidget {
  const GeminPageHeader({
    super.key,
    required this.title,
    required this.isTv,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.trailing,
  });

  final String title;
  final bool isTv;
  final String? eyebrow;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPaddingFor(isTv),
        isTv ? 26 : 14,
        horizontalPaddingFor(isTv),
        isTv ? 14 : 10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (leading != null) ...<Widget>[
            Padding(padding: const EdgeInsets.only(top: 4), child: leading),
            SizedBox(width: isTv ? 16 : 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (eyebrow != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 16,
                          height: 2,
                          color: accent,
                          margin: const EdgeInsets.only(right: 8),
                        ),
                        Flexible(
                          child: Text(
                            eyebrow!.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.8,
                              fontSize: isTv ? 12 : 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  title,
                  style:
                      (isTv ? text.headlineLarge : text.headlineMedium)?.copyWith(
                        fontSize: isTv ? 34 : 26,
                      ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 5),
                  Text(
                    subtitle!,
                    style: text.bodyMedium?.copyWith(
                      fontSize: isTv ? 15 : 13.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Primary/secondary action button that works with touch and D-pad.
class GeminButton extends StatelessWidget {
  const GeminButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isTv = false,
    this.primary = true,
    this.memoryKey,
    this.compact = false,
    this.destructive = false,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isTv;
  final bool primary;
  final String? memoryKey;
  final bool compact;
  final bool destructive;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final enabled = onPressed != null;
    return TvFocusable(
      memoryKey: memoryKey,
      autofocus: autofocus,
      enabled: enabled,
      onActivate: onPressed,
      builder: (context, focused) {
        final background = primary
            ? (destructive ? GeminColors.danger : accent)
            : GeminColors.surfaceHigh;
        final foreground = primary
            ? GeminColors.ink
            : (destructive ? GeminColors.danger : GeminColors.cream);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : (isTv ? 20 : 16),
            vertical: compact ? 8 : (isTv ? 13 : 11),
          ),
          decoration: BoxDecoration(
            color: enabled
                ? background
                : GeminColors.surfaceHigh.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(isTv ? 14 : 12),
            border: Border.all(
              color: focused
                  ? (primary ? GeminColors.cream : accent)
                  : (primary
                        ? Colors.transparent
                        : GeminColors.outline.withValues(alpha: 0.8)),
              width: focused ? 2.5 : 1,
            ),
            boxShadow: focused
                ? <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(
                  icon,
                  size: compact ? 17 : (isTv ? 21 : 18),
                  color: enabled
                      ? foreground
                      : GeminColors.muted.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  color: enabled
                      ? foreground
                      : GeminColors.muted.withValues(alpha: 0.6),
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 13 : (isTv ? 15.5 : 14),
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Round back button used by pushed sub-screens.
class GeminBackButton extends StatelessWidget {
  const GeminBackButton({
    super.key,
    required this.onPressed,
    this.isTv = false,
    this.memoryKey,
    this.autofocus = false,
  });

  final VoidCallback onPressed;
  final bool isTv;
  final String? memoryKey;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TvFocusable(
      memoryKey: memoryKey,
      autofocus: autofocus,
      onActivate: onPressed,
      builder: (context, focused) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          width: isTv ? 48 : 42,
          height: isTv ? 48 : 42,
          decoration: BoxDecoration(
            color: GeminColors.surfaceHigh,
            shape: BoxShape.circle,
            border: Border.all(
              color: focused
                  ? accent
                  : GeminColors.outline.withValues(alpha: 0.8),
              width: focused ? 2.5 : 1,
            ),
            boxShadow: focused
                ? <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.4),
                      blurRadius: 16,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Icon(
            Icons.arrow_back_rounded,
            color: GeminColors.cream,
            size: isTv ? 24 : 21,
          ),
        );
      },
    );
  }
}

/// Refresh control used in headers and error banners.
class GeminRefreshButton extends StatelessWidget {
  const GeminRefreshButton({super.key, required this.isTv, this.memoryKey});

  final bool isTv;
  final String? memoryKey;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CatalogController>();
    final busy = controller.isBusy;
    return GeminButton(
      label: busy ? 'Refreshing' : 'Refresh',
      icon: busy ? Icons.sync_rounded : Icons.refresh_rounded,
      isTv: isTv,
      primary: false,
      compact: !isTv,
      memoryKey: memoryKey,
      onPressed: busy
          ? null
          : () => refreshCatalogWithFeedback(context, controller),
    );
  }
}

/// Empty-state panel shared by favorites, recent, search, and empty sources.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.isTv = false,
    this.actionLabel,
    this.onAction,
    this.actionMemoryKey,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool isTv;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? actionMemoryKey;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isTv ? 48 : 28,
          vertical: 32,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: isTv ? 84 : 72,
                height: isTv ? 84 : 72,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.28)),
                ),
                child: Icon(icon, color: accent, size: isTv ? 38 : 32),
              ),
              SizedBox(height: isTv ? 24 : 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: (isTv ? text.headlineSmall : text.titleLarge)?.copyWith(
                  fontFamily: 'Sora',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  fontSize: isTv ? 15 : 14,
                  height: 1.5,
                ),
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: 22),
                GeminButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  isTv: isTv,
                  icon: Icons.refresh_rounded,
                  memoryKey: actionMemoryKey,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Formats the failed-source warning line.
String failedSourcesSummary(Catalog catalog) {
  final names = catalog.failedSources
      .map((status) => status.source.name)
      .toList(growable: false);
  return names.join(', ');
}

/// Warning banner shown whenever at least one enabled source failed but the
/// rest of the catalog is usable.
class SourceFailureBanner extends StatelessWidget {
  const SourceFailureBanner({
    super.key,
    required this.catalog,
    required this.isTv,
    required this.onRetry,
  });

  final Catalog catalog;
  final bool isTv;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failed = catalog.failedSources;
    final loaded = catalog.loadedSources.length;
    final total = catalog.sources.length;
    final names = failedSourcesSummary(catalog);
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        horizontalPaddingFor(isTv),
        0,
        horizontalPaddingFor(isTv),
        isTv ? 14 : 10,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isTv ? 18 : 14,
        vertical: isTv ? 12 : 10,
      ),
      decoration: BoxDecoration(
        color: GeminColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: GeminColors.warning.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.warning_amber_rounded,
            color: GeminColors.warning,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${failed.length} of $total sources failed ($names). '
              'Showing $loaded loaded source${loaded == 1 ? '' : 's'}.',
              maxLines: isTv ? 2 : 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: GeminColors.cream,
                fontSize: isTv ? 14 : 12.5,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GeminButton(
            label: 'Details',
            isTv: isTv,
            primary: false,
            compact: true,
            memoryKey: 'shell:fail-details',
            onPressed: () => showSourceFailureDetails(context, catalog),
          ),
          const SizedBox(width: 8),
          GeminButton(
            label: 'Retry',
            isTv: isTv,
            primary: false,
            compact: true,
            memoryKey: 'shell:fail-retry',
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

Future<void> showSourceFailureDetails(
  BuildContext context,
  Catalog catalog,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final text = Theme.of(dialogContext).textTheme;
      return AlertDialog(
        title: const Text('Source diagnostics'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final status in catalog.sources)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              status.isLoaded
                                  ? Icons.check_circle_rounded
                                  : Icons.error_outline_rounded,
                              size: 18,
                              color: status.isLoaded
                                  ? GeminColors.aqua
                                  : GeminColors.danger,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                status.source.name,
                                style: text.titleSmall?.copyWith(
                                  color: GeminColors.cream,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              status.isLoaded
                                  ? '${status.channelCount} channels'
                                  : 'Failed',
                              style: text.labelSmall?.copyWith(
                                color: status.isLoaded
                                    ? GeminColors.aqua
                                    : GeminColors.danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          status.isLoaded
                              ? '${status.categoryCount} categories · '
                                    '${status.warnings.length} skipped item${status.warnings.length == 1 ? '' : 's'}'
                              : (status.error ?? 'The source could not be loaded.'),
                          style: text.bodySmall?.copyWith(
                            color: GeminColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (catalog.warnings.isNotEmpty) ...<Widget>[
                  const Divider(),
                  Text(
                    'Skipped configuration items',
                    style: text.titleSmall?.copyWith(color: GeminColors.cream),
                  ),
                  const SizedBox(height: 6),
                  for (final warning in catalog.warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• $warning',
                        style: text.bodySmall?.copyWith(
                          color: GeminColors.muted,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

/// Remote channel/category logo with branded fallback. Uses `davlink` as
/// User-Agent for logo requests.
class ChannelLogo extends StatelessWidget {
  const ChannelLogo({
    super.key,
    required this.logoUrl,
    required this.name,
    this.size = 44,
  });

  final String? logoUrl;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: GeminColors.surfaceHighest,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: GeminColors.outline.withValues(alpha: 0.7)),
      ),
      child: name.trim().isEmpty
          ? const Icon(Icons.live_tv_rounded, color: GeminColors.muted)
          : Text(
              name.trim().substring(0, 1).toUpperCase(),
              style: TextStyle(
                fontFamily: 'Sora',
                fontWeight: FontWeight.w700,
                color: GeminColors.cream,
                fontSize: size * 0.42,
              ),
            ),
    );
    final url = logoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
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

class ChannelFormatBadge extends StatelessWidget {
  const ChannelFormatBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GeminPill(label: label, color: accent);
  }
}

/// Channel card used in rails (compact vertical) and grids (horizontal).
/// Touch activates on phones; D-pad Select activates on TV. On TV the favorite
/// state is shown as an indicator and toggled from the fullscreen player.
class ChannelCard extends StatelessWidget {
  const ChannelCard({
    super.key,
    required this.channel,
    required this.isTv,
    required this.favorite,
    required this.showStreamBadge,
    required this.onPlay,
    this.onFavoriteToggle,
    this.memoryKey,
    this.autofocus = false,
    this.showSource = true,
    this.lastWatchedAt,
    this.forceHorizontal = false,
  });

  final Channel channel;
  final bool isTv;
  final bool favorite;
  final bool showStreamBadge;
  final VoidCallback onPlay;
  final VoidCallback? onFavoriteToggle;
  final String? memoryKey;
  final bool autofocus;
  final bool showSource;

  /// Grid cells are sized for the horizontal (logo + text) card regardless of
  /// their width, so narrow grids never pick the taller rail-style card.
  final bool forceHorizontal;

  /// Optional local watch timestamp (Recent screen) rendered as relative time.
  final DateTime? lastWatchedAt;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = forceHorizontal || constraints.maxWidth >= 310;
        return TvFocusable(
          memoryKey: memoryKey,
          autofocus: autofocus,
          onActivate: onPlay,
          builder: (context, focused) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    focused ? GeminColors.surfaceHighest : GeminColors.surfaceHigh,
                    GeminColors.surface,
                  ],
                ),
                borderRadius: BorderRadius.circular(isTv ? 22 : 18),
                border: Border.all(
                  color: focused
                      ? accent
                      : GeminColors.outline.withValues(alpha: 0.65),
                  width: focused ? 2.5 : 1,
                ),
                boxShadow: focused
                    ? <BoxShadow>[
                        BoxShadow(
                          color: accent.withValues(alpha: 0.34),
                          blurRadius: 22,
                          spreadRadius: 1,
                        ),
                      ]
                    : const <BoxShadow>[],
              ),
              padding: EdgeInsets.all(isTv ? 16 : 13),
              child: horizontal
                  ? _buildHorizontal(context, focused)
                  : _buildVertical(context, focused),
            );
          },
        );
      },
    );
  }

  Widget _buildVertical(BuildContext context, bool focused) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            ChannelLogo(
              logoUrl: channel.logoUrl,
              name: channel.name,
              size: isTv ? 44 : 38,
            ),
            const Spacer(),
            if (showStreamBadge)
              ChannelFormatBadge(label: channel.streamType.label),
          ],
        ),
        SizedBox(height: isTv ? 12 : 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Flexible(
                child: Text(
                  channel.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    fontSize: isTv ? 17.5 : 15,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                channel.categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: GeminColors.muted,
                  fontSize: isTv ? 13 : 11.5,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: isTv ? 10 : 8),
        Row(
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: focused ? accent : GeminColors.aqua,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                showSource ? channel.sourceName : 'Live channel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(
                  color: GeminColors.muted,
                  fontSize: isTv ? 12 : 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _favoriteControl(context, size: isTv ? 30 : 28),
          ],
        ),
      ],
    );
  }

  Widget _buildHorizontal(BuildContext context, bool focused) {
    final text = Theme.of(context).textTheme;
    final subtitle = showSource
        ? '${channel.categoryName} · ${channel.sourceName}'
        : channel.categoryName;
    return Row(
      children: <Widget>[
        ChannelLogo(
          logoUrl: channel.logoUrl,
          name: channel.name,
          size: isTv ? 58 : 48,
        ),
        SizedBox(width: isTv ? 16 : 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        fontSize: isTv ? 18 : 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (showStreamBadge) ...<Widget>[
                    const SizedBox(width: 8),
                    ChannelFormatBadge(label: channel.streamType.label),
                  ],
                ],
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: GeminColors.muted,
                  fontSize: isTv ? 13.5 : 12,
                ),
              ),
              if (lastWatchedAt != null) ...<Widget>[
                const SizedBox(height: 3),
                Text(
                  'Last watched ${formatRelativeTime(lastWatchedAt!, DateTime.now())}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    color: GeminColors.aqua,
                    fontWeight: FontWeight.w700,
                    fontSize: isTv ? 12 : 11,
                  ),
                ),
              ],
              if (channel.description.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 3),
                Text(
                  channel.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: GeminColors.muted.withValues(alpha: 0.8),
                    fontSize: isTv ? 12.5 : 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        _favoriteControl(context, size: isTv ? 34 : 30),
      ],
    );
  }

  Widget _favoriteControl(BuildContext context, {required double size}) {
    final accent = Theme.of(context).colorScheme.primary;
    if (onFavoriteToggle != null) {
      return SizedBox(
        width: size + 2,
        height: size + 2,
        child: IconButton(
          onPressed: onFavoriteToggle,
          padding: EdgeInsets.zero,
          iconSize: size * 0.68,
          tooltip: favorite ? 'Remove from favorites' : 'Add to favorites',
          icon: Icon(
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: favorite ? accent : GeminColors.muted,
          ),
        ),
      );
    }
    if (!favorite) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Icon(
        Icons.favorite_rounded,
        size: size * 0.62,
        color: accent,
      ),
    );
  }
}

/// Horizontal scrolling rail of channels. The parent provides the section
/// title so each screen can compose headers and rails with its own padding.
class ChannelRail extends StatelessWidget {
  const ChannelRail({
    super.key,
    required this.channels,
    required this.isTv,
    required this.memoryPrefix,
    required this.isFavorite,
    required this.onPlay,
    required this.showStreamBadges,
    this.onFavoriteToggle,
    this.showSource = true,
  });

  final List<Channel> channels;
  final bool isTv;
  final String memoryPrefix;
  final bool Function(String channelId) isFavorite;
  final ValueChanged<Channel> onPlay;
  final ValueChanged<Channel>? onFavoriteToggle;
  final bool showStreamBadges;
  final bool showSource;

  @override
  Widget build(BuildContext context) {
    final cardWidth = isTv ? 276.0 : 170.0;
    final railHeight = isTv ? 192.0 : 156.0;
    final side = horizontalPaddingFor(isTv);
    return SizedBox(
      height: railHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        itemCount: channels.length,
        separatorBuilder: (context, index) => SizedBox(width: isTv ? 16 : 12),
        itemBuilder: (context, index) {
          final channel = channels[index];
          return SizedBox(
            width: cardWidth,
            child: ChannelCard(
              channel: channel,
              isTv: isTv,
              favorite: isFavorite(channel.id),
              showStreamBadge: showStreamBadges,
              showSource: showSource,
              onPlay: () => onPlay(channel),
              onFavoriteToggle: onFavoriteToggle == null
                  ? null
                  : () => onFavoriteToggle!(channel),
              memoryKey: '$memoryPrefix:${channel.id}',
            ),
          );
        },
      ),
    );
  }
}

/// Adaptive channel grid for category, search, and favorites screens.
class ChannelGrid extends StatelessWidget {
  const ChannelGrid({
    super.key,
    required this.channels,
    required this.isTv,
    required this.memoryPrefix,
    required this.isFavorite,
    required this.onPlay,
    required this.showStreamBadges,
    this.onFavoriteToggle,
    this.padding,
    this.showSource = true,
    this.autofocusFirst = false,
  });

  final List<Channel> channels;
  final bool isTv;
  final String memoryPrefix;
  final bool Function(String channelId) isFavorite;
  final ValueChanged<Channel> onPlay;
  final ValueChanged<Channel>? onFavoriteToggle;
  final bool showStreamBadges;
  final EdgeInsetsGeometry? padding;
  final bool showSource;
  final bool autofocusFirst;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxExtent = isTv ? 470.0 : 560.0;
        final columns = (constraints.maxWidth / maxExtent).ceil().clamp(1, 4);
        final horizontal = horizontalPaddingFor(isTv);
        final gap = isTv ? 16.0 : 12.0;
        return GridView.builder(
          padding:
              padding ??
              EdgeInsets.fromLTRB(horizontal, 4, horizontal, isTv ? 36 : 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: gap,
            mainAxisSpacing: gap,
            mainAxisExtent: isTv ? 132 : 112,
          ),
          itemCount: channels.length,
          itemBuilder: (context, index) {
            final channel = channels[index];
            return ChannelCard(
              channel: channel,
              isTv: isTv,
              favorite: isFavorite(channel.id),
              showStreamBadge: showStreamBadges,
              showSource: showSource,
              onPlay: () => onPlay(channel),
              onFavoriteToggle: onFavoriteToggle == null
                  ? null
                  : () => onFavoriteToggle!(channel),
              memoryKey: '$memoryPrefix:${channel.id}',
              autofocus: autofocusFirst && index == 0,
              forceHorizontal: true,
            );
          },
        );
      },
    );
  }
}

IconData categoryIconFor(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('sport') || lower.contains('football') ||
      lower.contains('cricket')) {
    return Icons.sports_soccer_rounded;
  }
  if (lower.contains('news') || lower.contains('business')) {
    return Icons.newspaper_rounded;
  }
  if (lower.contains('movie') || lower.contains('cinema') ||
      lower.contains('entertain')) {
    return Icons.movie_creation_outlined;
  }
  if (lower.contains('music')) return Icons.music_note_rounded;
  if (lower.contains('kid') || lower.contains('child') ||
      lower.contains('cartoon')) {
    return Icons.child_care_rounded;
  }
  if (lower.contains('bangla') || lower.contains('deshi')) {
    return Icons.translate_rounded;
  }
  if (lower.contains('doc') || lower.contains('knowledge') ||
      lower.contains('science')) {
    return Icons.public_rounded;
  }
  return Icons.live_tv_rounded;
}

/// Category tile used on the Categories grid.
class CategoryCard extends StatelessWidget {
  const CategoryCard({
    super.key,
    required this.category,
    required this.isTv,
    required this.onOpen,
    this.memoryKey,
    this.showSource = true,
  });

  final ChannelCategory category;
  final bool isTv;
  final VoidCallback onOpen;
  final String? memoryKey;
  final bool showSource;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    final count = category.channels.length;
    return TvFocusable(
      memoryKey: memoryKey,
      onActivate: onOpen,
      builder: (context, focused) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.all(isTv ? 18 : 15),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                focused
                    ? accent.withValues(alpha: 0.20)
                    : GeminColors.surfaceHigh,
                GeminColors.surface,
              ],
            ),
            borderRadius: BorderRadius.circular(isTv ? 22 : 18),
            border: Border.all(
              color: focused
                  ? accent
                  : GeminColors.outline.withValues(alpha: 0.6),
              width: focused ? 2.5 : 1,
            ),
            boxShadow: focused
                ? <BoxShadow>[
                    BoxShadow(
                      color: accent.withValues(alpha: 0.32),
                      blurRadius: 22,
                      spreadRadius: 1,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: isTv ? 46 : 40,
                    height: isTv ? 46 : 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      categoryIconFor(category.name),
                      color: accent,
                      size: isTv ? 25 : 21,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: GeminColors.ink.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      style: text.labelSmall?.copyWith(
                        color: GeminColors.cream,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(
                  fontFamily: 'Sora',
                  fontWeight: FontWeight.w700,
                  fontSize: isTv ? 19 : 16,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                showSource
                    ? '${category.sourceName} · $count channel${count == 1 ? '' : 's'}'
                    : '$count channel${count == 1 ? '' : 's'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: GeminColors.muted,
                  fontSize: isTv ? 13 : 11.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Horizontal rail of category cards for the Home screen.
class CategoryRail extends StatelessWidget {
  const CategoryRail({
    super.key,
    required this.categories,
    required this.isTv,
    required this.memoryPrefix,
    required this.onOpen,
  });

  final List<ChannelCategory> categories;
  final bool isTv;
  final String memoryPrefix;
  final ValueChanged<ChannelCategory> onOpen;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: isTv ? 158 : 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: horizontalPaddingFor(isTv)),
        itemCount: categories.length,
        separatorBuilder: (context, index) => SizedBox(width: isTv ? 16 : 12),
        itemBuilder: (context, index) {
          final category = categories[index];
          return SizedBox(
            width: isTv ? 286 : 186,
            child: CategoryCard(
              category: category,
              isTv: isTv,
              onOpen: () => onOpen(category),
              memoryKey: '$memoryPrefix:${category.key}',
            ),
          );
        },
      ),
    );
  }
}

/// Resolves favorite ids against the fresh session catalog, preserving catalog
/// order and hiding unavailable channels.
List<Channel> resolveFavorites(Catalog catalog, Set<String> favoriteIds) {
  return List<Channel>.unmodifiable(
    catalog.channels.where((channel) => favoriteIds.contains(channel.id)),
  );
}

/// Reads the remote source order even when a source failed to load.
List<SourceConfig> failedSourceConfigs(Catalog catalog) {
  return catalog.failedSources.map((status) => status.source).toList();
}
