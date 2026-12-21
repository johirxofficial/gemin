import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/bootstrap_config.dart';
import '../../core/theme/gemin_theme.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/navigation/tv_focus.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/activity_controller.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';

/// Device-local preferences, loaded sources, and app information.
///
/// Everything on this screen is local; remote JSON is only read through the
/// refresh action, and tokens/headers/stream URLs are never displayed.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.isTv});

  final bool isTv;

  Future<void> _confirmClearHistory(
    BuildContext context,
    ActivityController activity,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear viewing history?'),
        content: const Text(
          'This removes Continue Watching and Recently Watched from this '
          'device. Favorites are kept.',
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
    if (confirmed == true) await activity.clear();
  }

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final prefs = context.watch<PreferencesController>();
    final activity = context.watch<ActivityController>();
    final app = catalog.config.app;
    final ui = catalog.config.ui;
    final effectiveLimit = prefs.effectiveHistoryLimit(ui.historyLimit);
    final side = horizontalPaddingFor(isTv);

    return Column(
      children: <Widget>[
        GeminPageHeader(
          eyebrow: 'PREFERENCES & INFO',
          title: 'Settings',
          subtitle:
              'Local playback preferences, viewing history, and session diagnostics.',
          isTv: isTv,
          trailing: GeminRefreshButton(
            isTv: isTv,
            memoryKey: 'settings:refresh',
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              side,
              4,
              side,
              isTv ? 40 : 30,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _SettingsSection(
                      title: 'Playback & display',
                      caption:
                          'These preferences are stored locally on this device.',
                      children: <Widget>[
                        _ToggleRow(
                          icon: Icons.closed_caption_rounded,
                          title: 'Show stream format badges',
                          subtitle:
                              'Label each channel with its configured format '
                              '(HLS, MP4, TS, DASH, and more).',
                          value: prefs.showStreamBadges,
                          memoryKey: 'settings:badges',
                          onChanged: prefs.setShowStreamBadges,
                        ),
                        const _RowDivider(),
                        _HistoryLimitRow(
                          effectiveLimit: effectiveLimit,
                          hostedDefault: ui.historyLimit,
                          hasOverride: prefs.historyLimitOverride != null,
                          isTv: isTv,
                          onDecrease: () => prefs.setHistoryLimit(
                            value: effectiveLimit - 5,
                            hostedDefault: ui.historyLimit,
                          ),
                          onIncrease: () => prefs.setHistoryLimit(
                            value: effectiveLimit + 5,
                            hostedDefault: ui.historyLimit,
                          ),
                          onReset: prefs.resetHistoryLimit,
                        ),
                      ],
                    ),
                    SizedBox(height: isTv ? 18 : 14),
                    _SettingsSection(
                      title: 'Local data',
                      caption:
                          'Only favorites, preferences, and channel ids of '
                          'watched channels are saved on this device.',
                      children: <Widget>[
                        _InfoRow(
                          icon: Icons.favorite_rounded,
                          title: 'Favorites',
                          subtitle:
                              '${prefs.favoriteCount} channel${prefs.favoriteCount == 1 ? '' : 's'} saved locally. '
                              'Unavailable channels stay saved but hidden.',
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const _RowDivider(),
                        _ActionRow(
                          icon: Icons.history_toggle_off_rounded,
                          title: 'Viewing history',
                          subtitle: activity.isLoaded
                              ? '${activity.localRecordCount} locally remembered channel${activity.localRecordCount == 1 ? '' : 's'}. '
                                    '${activity.unavailableCount(catalog)} currently hidden from the catalog.'
                              : 'Loading local viewing history…',
                          actionLabel: activity.localRecordCount == 0
                              ? null
                              : 'Clear history',
                          memoryKey: 'settings:clear-history',
                          destructive: true,
                          onPressed: activity.localRecordCount == 0
                              ? null
                              : () => _confirmClearHistory(context, activity),
                        ),
                      ],
                    ),
                    SizedBox(height: isTv ? 18 : 14),
                    _SettingsSection(
                      title: 'Loaded sources',
                      caption:
                          'Fetched fresh at every launch and manual refresh. '
                          'Diagnostics never show stream URLs or request headers.',
                      trailing: catalog.hasPartialFailure
                          ? GeminButton(
                              label: 'Details',
                              isTv: isTv,
                              primary: false,
                              compact: true,
                              memoryKey: 'settings:source-details',
                              onPressed: () =>
                                  showSourceFailureDetails(context, catalog),
                            )
                          : null,
                      children: <Widget>[
                        for (var i = 0; i < catalog.sources.length; i++) ...[
                          if (i > 0) const _RowDivider(),
                          _SourceRow(
                            name: catalog.sources[i].source.name,
                            loaded: catalog.sources[i].isLoaded,
                            detail: catalog.sources[i].isLoaded
                                ? '${catalog.sources[i].channelCount} channels · '
                                      '${catalog.sources[i].categoryCount} categories'
                                : (catalog.sources[i].error ??
                                      'The source could not be loaded.'),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: isTv ? 18 : 14),
                    _SettingsSection(
                      title: 'About',
                      caption: 'Branding and content come from hosted app.json.',
                      children: <Widget>[
                        _AboutHeader(
                          appName: app.name,
                          version: app.version,
                          description: app.description,
                          isTv: isTv,
                        ),
                        const _RowDivider(),
                        _InfoRow(
                          icon: Icons.code_rounded,
                          title: 'Developer',
                          subtitle:
                              '${BootstrapConfig.developer} · Gemin client '
                              '${BootstrapConfig.clientVersion}',
                        ),
                        const _RowDivider(),
                        _InfoRow(
                          icon: Icons.stream_rounded,
                          title: 'Playback formats',
                          subtitle:
                              'HLS (.m3u8) · MP4 · Raw .ts · DASH · WebM · '
                              'MKV · MOV · FLV, as supported by the device '
                              'ExoPlayer. Per-channel headers, Referer, '
                              'cookies, and tokens are applied at playback.',
                        ),
                        const _RowDivider(),
                        _InfoRow(
                          icon: Icons.shield_outlined,
                          title: 'Privacy',
                          subtitle:
                              'The channel catalog is never cached to disk. '
                              'Request headers, tokens, and cookies are never '
                              'logged or stored.',
                        ),
                        const _RowDivider(),
                        const _ConfigUrlRow(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.caption,
    required this.children,
    this.trailing,
  });

  final String title;
  final String caption;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title.toUpperCase(),
                      style: text.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      caption,
                      style: text.bodySmall?.copyWith(
                        color: GeminColors.muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
        ),
        GeminPanel(
          padding: EdgeInsets.zero,
          radius: 20,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Divider(
        height: 1,
        thickness: 1,
        color: GeminColors.outline.withValues(alpha: 0.45),
      ),
    );
  }
}

class _RowShell extends StatelessWidget {
  const _RowShell({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: text.titleSmall?.copyWith(
                    color: GeminColors.cream,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: text.bodySmall?.copyWith(
                    color: GeminColors.muted,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.color = GeminColors.aqua,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      icon: icon,
      iconColor: color,
      title: title,
      subtitle: subtitle,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onPressed,
    required this.memoryKey,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onPressed;
  final String memoryKey;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      icon: icon,
      iconColor: destructive ? GeminColors.danger : GeminColors.aqua,
      title: title,
      subtitle: subtitle,
      trailing: actionLabel == null
          ? null
          : GeminButton(
              label: actionLabel!,
              isTv: true,
              primary: false,
              compact: true,
              destructive: destructive,
              memoryKey: memoryKey,
              onPressed: onPressed,
            ),
    );
  }
}

/// D-pad-friendly toggle row. Entire row is one focus stop.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.memoryKey,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final String memoryKey;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return TvFocusable(
      memoryKey: memoryKey,
      onActivate: () => onChanged(!value),
      builder: (context, focused) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          decoration: BoxDecoration(
            color: focused
                ? accent.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: focused
                  ? accent.withValues(alpha: 0.75)
                  : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: _RowShell(
            icon: icon,
            iconColor: accent,
            title: title,
            subtitle: subtitle,
            trailing: _GeminSwitch(value: value),
          ),
        );
      },
    );
  }
}

class _GeminSwitch extends StatelessWidget {
  const _GeminSwitch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Semantics(
      toggled: value,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value
              ? accent
              : GeminColors.surfaceHighest,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: value
                ? accent
                : GeminColors.outline.withValues(alpha: 0.9),
          ),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: value ? GeminColors.ink : GeminColors.muted,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryLimitRow extends StatelessWidget {
  const _HistoryLimitRow({
    required this.effectiveLimit,
    required this.hostedDefault,
    required this.hasOverride,
    required this.isTv,
    required this.onDecrease,
    required this.onIncrease,
    required this.onReset,
  });

  final int effectiveLimit;
  final int hostedDefault;
  final bool hasOverride;
  final bool isTv;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final atMin = effectiveLimit <= 1;
    final atMax = effectiveLimit >= 100;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.history_rounded, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Viewing history depth',
                      style: text.titleSmall?.copyWith(
                        color: GeminColors.cream,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'How many recently watched channels are remembered '
                      'locally. Hosted default: $hostedDefault. '
                      '${hasOverride ? 'Custom override active.' : 'Using hosted default.'}',
                      style: text.bodySmall?.copyWith(
                        color: GeminColors.muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              GeminButton(
                label: '−5',
                isTv: true,
                primary: false,
                compact: true,
                memoryKey: 'settings:limit-down',
                onPressed: atMin ? null : onDecrease,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 98),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: GeminColors.ink.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  '$effectiveLimit channel${effectiveLimit == 1 ? '' : 's'}',
                  key: const ValueKey<String>('settings:history-limit-value'),
                  style: text.titleSmall?.copyWith(
                    color: GeminColors.cream,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              GeminButton(
                label: '+5',
                isTv: true,
                primary: false,
                compact: true,
                memoryKey: 'settings:limit-up',
                onPressed: atMax ? null : onIncrease,
              ),
              if (hasOverride)
                GeminButton(
                  label: 'Use default',
                  icon: Icons.restart_alt_rounded,
                  isTv: true,
                  primary: false,
                  compact: true,
                  memoryKey: 'settings:limit-reset',
                  onPressed: onReset,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.name,
    required this.loaded,
    required this.detail,
  });

  final String name;
  final bool loaded;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final tone = loaded ? GeminColors.aqua : GeminColors.danger;
    return _RowShell(
      icon: loaded ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
      iconColor: tone,
      title: name,
      subtitle: detail,
      trailing: GeminPill(
        label: loaded ? 'Loaded' : 'Failed',
        color: tone,
      ),
    );
  }
}

class _AboutHeader extends StatelessWidget {
  const _AboutHeader({
    required this.appName,
    required this.version,
    required this.description,
    required this.isTv,
  });

  final String appName;
  final String version;
  final String description;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GeminMark(size: isTv ? 58 : 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        appName,
                        style: text.titleLarge?.copyWith(
                          fontFamily: 'Sora',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (version.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      GeminPill(label: 'v$version', color: GeminColors.aqua),
                    ],
                  ],
                ),
                if (description.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: text.bodySmall?.copyWith(
                      color: GeminColors.muted,
                      fontSize: isTv ? 13.5 : 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigUrlRow extends StatelessWidget {
  const _ConfigUrlRow();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.link_rounded,
                size: 20,
                color: GeminColors.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bootstrap configuration URL',
                  style: text.titleSmall?.copyWith(
                    color: GeminColors.cream,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            BootstrapConfig.configUrl,
            style: text.bodySmall?.copyWith(
              color: GeminColors.muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
