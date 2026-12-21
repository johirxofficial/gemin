import 'package:material_ui/material_ui.dart';

/// Gemin's midnight, amber, and aqua palette.
abstract final class GeminColors {
  static const Color ink = Color(0xFF080C12);
  static const Color surface = Color(0xFF0F1621);
  static const Color surfaceHigh = Color(0xFF16202E);
  static const Color surfaceHighest = Color(0xFF1D2A3B);
  static const Color outline = Color(0xFF2B3A4E);
  static const Color cream = Color(0xFFF4F1EA);
  static const Color muted = Color(0xFF9AA8BA);
  static const Color amber = Color(0xFFFFB454);
  static const Color aqua = Color(0xFF5BD6C4);
  static const Color danger = Color(0xFFFF6B6B);
  static const Color warning = Color(0xFFFFC857);
}

abstract final class GeminTheme {
  static const Color defaultAccent = GeminColors.amber;

  static Color parseAccent(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null || cleaned.length != 6) return defaultAccent;
    return Color(0xFF000000 | parsed);
  }

  static ThemeData build({String accentHex = '#FFB454'}) {
    final accent = parseAccent(accentHex);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: accent,
          onPrimary: GeminColors.ink,
          secondary: GeminColors.aqua,
          onSecondary: GeminColors.ink,
          surface: GeminColors.surface,
          onSurface: GeminColors.cream,
          error: GeminColors.danger,
          onError: GeminColors.ink,
          outline: GeminColors.outline,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: GeminColors.ink,
      fontFamily: 'Manrope',
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );

    final text = base.textTheme
        .apply(
          bodyColor: GeminColors.cream,
          displayColor: GeminColors.cream,
          fontFamily: 'Manrope',
        )
        .copyWith(
          displayLarge: base.textTheme.displayLarge?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w700,
            letterSpacing: -1.6,
            height: 1.05,
            color: GeminColors.cream,
          ),
          displayMedium: base.textTheme.displayMedium?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
            height: 1.08,
            color: GeminColors.cream,
          ),
          displaySmall: base.textTheme.displaySmall?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: GeminColors.cream,
          ),
          headlineLarge: base.textTheme.headlineLarge?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: GeminColors.cream,
          ),
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: GeminColors.cream,
          ),
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w600,
            color: GeminColors.cream,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w600,
            color: GeminColors.cream,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: GeminColors.cream,
          ),
          bodyLarge: base.textTheme.bodyLarge?.copyWith(
            color: GeminColors.cream,
            height: 1.45,
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            color: GeminColors.muted,
            height: 1.45,
          ),
          labelLarge: base.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        );

    return base.copyWith(
      textTheme: text,
      dividerColor: GeminColors.outline.withValues(alpha: 0.6),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: GeminColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: GeminColors.outline.withValues(alpha: 0.8)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GeminColors.surfaceHighest,
        contentTextStyle: text.bodyMedium?.copyWith(color: GeminColors.cream),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.35),
        selectionHandleColor: accent,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: GeminColors.surfaceHighest,
      ),
    );
  }
}
