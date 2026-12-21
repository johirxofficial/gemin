import 'package:material_ui/material_ui.dart';

import '../../core/theme/gemin_theme.dart';

/// Ambient midnight backdrop shared by startup and error states.
class GeminBackdrop extends StatelessWidget {
  const GeminBackdrop({
    super.key,
    required this.child,
    this.glowAlignment = const Alignment(-0.7, -0.8),
  });

  final Widget child;
  final Alignment glowAlignment;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GeminColors.ink,
        gradient: RadialGradient(
          center: glowAlignment,
          radius: 1.15,
          colors: <Color>[
            accent.withValues(alpha: 0.20),
            GeminColors.ink,
            GeminColors.ink,
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
      ),
      child: child,
    );
  }
}

/// The primary Gemin mark from bundled brand assets.
class GeminMark extends StatelessWidget {
  const GeminMark({super.key, this.size = 56, this.splash = false});

  final double size;
  final bool splash;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      splash ? 'assets/branding/splash_mark.png' : 'assets/branding/logo_mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Gemin logo',
    );
  }
}

/// Mark + wordmark lockup used in headers and navigation.
class GeminBrandLockup extends StatelessWidget {
  const GeminBrandLockup({
    super.key,
    required this.name,
    this.tagline,
    this.compact = false,
  });

  final String name;
  final String? tagline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GeminMark(size: compact ? 34 : 42),
        SizedBox(width: compact ? 10 : 12),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (compact ? textTheme.titleLarge : textTheme.headlineSmall)
                    ?.copyWith(
                      fontFamily: 'Sora',
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      height: 1.05,
                    ),
              ),
              if (tagline != null && tagline!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  tagline!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: GeminColors.muted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Soft rounded surface used for settings, dialogs, and info panels.
class GeminPanel extends StatelessWidget {
  const GeminPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.radius = 22,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? GeminColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? GeminColors.outline.withValues(alpha: 0.55),
        ),
      ),
      child: child,
    );
  }
}

/// Small uppercase metadata pill.
class GeminPill extends StatelessWidget {
  const GeminPill({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? GeminColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: filled ? 0.92 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: tone.withValues(alpha: filled ? 1 : 0.38),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: filled ? GeminColors.ink : tone),
            const SizedBox(width: 4),
          ],
          Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: filled ? GeminColors.ink : tone,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              fontSize: 10,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
