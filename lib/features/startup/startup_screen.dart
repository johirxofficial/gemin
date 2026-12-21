import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/bootstrap_config.dart';
import '../../core/theme/gemin_theme.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';

/// Branded startup screen shown while the remote app.json and sources load.
class StartupScreen extends StatelessWidget {
  const StartupScreen({super.key, required this.isTv});

  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CatalogController>();
    final message = controller.progressMessage.isEmpty
        ? 'Fetching fresh configuration…'
        : controller.progressMessage;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: GeminColors.ink,
      body: GeminBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    GeminMark(size: isTv ? 128 : 104, splash: true),
                    SizedBox(height: isTv ? 22 : 18),
                    Text(
                      BootstrapConfig.brandName.toUpperCase(),
                      style:
                          (isTv ? text.displayMedium : text.displaySmall)?.copyWith(
                            fontFamily: 'Sora',
                            fontWeight: FontWeight.w700,
                            letterSpacing: isTv ? 7 : 5,
                            color: GeminColors.cream,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      BootstrapConfig.brandTagline,
                      style: text.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: isTv ? 18 : 15,
                      ),
                    ),
                    SizedBox(height: isTv ? 40 : 32),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.8,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    SizedBox(height: isTv ? 22 : 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        message,
                        key: ValueKey<String>(message),
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: GeminColors.cream,
                          fontSize: isTv ? 16 : 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Fetching live sources now. Gemin never stores a cached '
                      'channel catalog.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: GeminColors.muted,
                        fontSize: isTv ? 14 : 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fatal startup failure: bootstrap fetch or validation failed, every enabled
/// source failed, or the remote schema is unsupported. Offers an explicit
/// retry and never shows a stale catalog.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({
    super.key,
    required this.isTv,
    required this.message,
    required this.details,
    required this.onRetry,
  });

  final bool isTv;
  final String message;
  final List<String> details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CatalogController>();
    final text = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: GeminColors.ink,
      body: GeminBackdrop(
        glowAlignment: const Alignment(0.6, -0.8),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isTv ? 48 : 24,
                vertical: 28,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: GeminPanel(
                  padding: EdgeInsets.all(isTv ? 34 : 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      GeminMark(size: isTv ? 72 : 60),
                      const SizedBox(height: 18),
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: GeminColors.danger.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.cloud_off_rounded,
                          color: GeminColors.danger,
                          size: 27,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Gemin couldn\'t load its channels',
                        textAlign: TextAlign.center,
                        style: (isTv ? text.headlineMedium : text.headlineSmall)
                            ?.copyWith(
                              fontFamily: 'Sora',
                              fontWeight: FontWeight.w700,
                              fontSize: isTv ? 28 : 22,
                            ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: text.bodyMedium?.copyWith(
                          color: GeminColors.cream,
                          fontSize: isTv ? 16 : 14,
                          height: 1.5,
                        ),
                      ),
                      if (details.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: GeminColors.ink.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: GeminColors.outline.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'What failed',
                                style: text.labelMedium?.copyWith(
                                  color: GeminColors.muted,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final detail in details)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Container(
                                          width: 5,
                                          height: 5,
                                          decoration: const BoxDecoration(
                                            color: GeminColors.danger,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          detail,
                                          style: text.bodySmall?.copyWith(
                                            color: GeminColors.cream,
                                            fontSize: isTv ? 14 : 12.5,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: isTv ? 24 : 20),
                      GeminButton(
                        label: controller.isBusy ? 'Loading…' : 'Try again',
                        icon: Icons.refresh_rounded,
                        isTv: isTv,
                        autofocus: isTv,
                        memoryKey: 'startup:retry',
                        onPressed: controller.isBusy ? null : onRetry,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Hosted configuration',
                        style: text.labelSmall?.copyWith(
                          color: GeminColors.muted,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        BootstrapConfig.configUrl,
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(
                          color: accent.withValues(alpha: 0.92),
                          fontSize: isTv ? 12.5 : 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
