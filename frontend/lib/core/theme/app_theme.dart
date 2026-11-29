// ignore: deprecated_member_use, a2ui_flutter renders with flutter/material (not material_ui)
import 'package:flutter/material.dart';

/// Design tokens: warm ivory, plum text, rose-berry brand gradient, peach and
/// teal accents, soft glass cards.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.onInk,
    required this.background,
    required this.line,
    required this.muted,
    required this.accent,
    required this.rose,
    required this.roseLight,
    required this.roseSoft,
    required this.peach,
    required this.success,
    required this.successSoft,
    required this.glass,
  });

  final Color ink; // plum: headings, strong text
  final Color onInk;
  final Color background; // ivory page
  final Color line; // soft rose hairline
  final Color muted; // secondary text
  final Color accent; // links, icons (rose)
  final Color rose; // brand
  final Color roseLight;
  final Color roseSoft;
  final Color peach;
  final Color success; // care teal: "speak now", safe states
  final Color successSoft;
  final Color glass; // translucent card fill

  LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [rose, roseLight],
  );

  static const light = AppPalette(
    ink: Color(0xFF2B1D26),
    onInk: Colors.white,
    background: Color(0xFFFDF8F5),
    line: Color(0x1FC83E67),
    muted: Color(0xFF6B5763),
    accent: Color(0xFFC83E67),
    rose: Color(0xFFC83E67),
    roseLight: Color(0xFFE66482),
    roseSoft: Color(0xFFFCE4EC),
    peach: Color(0xFFFDE6DC),
    success: Color(0xFF1E7E74),
    successSoft: Color(0xFFE6F4F1),
    glass: Color(0xD1FFFFFF),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light, AppPalette.light);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final isLight = brightness == Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: p.rose,
          brightness: brightness,
        ).copyWith(
          primary: p.rose,
          onPrimary: Colors.white,
          primaryContainer: p.roseSoft,
          onPrimaryContainer: p.ink,
          secondary: p.success,
          tertiary: isLight ? const Color(0xFFC27803) : const Color(0xFFF5B941),
          tertiaryContainer: isLight
              ? const Color(0xFFFFF3DC)
              : const Color(0xFF3B2B0A),
          onTertiaryContainer: isLight
              ? const Color(0xFF7A4A02)
              : const Color(0xFFFDE3A7),
          error: isLight ? const Color(0xFFD23C3C) : const Color(0xFFFF8A80),
          errorContainer: isLight
              ? const Color(0xFFFDECEC)
              : const Color(0xFF4A1C1C),
          onErrorContainer: isLight
              ? const Color(0xFF8E1F1F)
              : const Color(0xFFFFD6D2),
          surface: isLight ? Colors.white : const Color(0xFF241820),
          onSurface: p.ink,
          surfaceContainerLowest: p.background,
          surfaceContainerLow: isLight
              ? const Color(0xFFFFFBF9)
              : const Color(0xFF221720),
          surfaceContainer: isLight
              ? const Color(0xFFFBF3EF)
              : const Color(0xFF2A1D25),
          surfaceContainerHighest: isLight
              ? const Color(0xFFF6ECE8)
              : const Color(0xFF33242D),
          outline: p.muted,
          outlineVariant: p.line,
          onSurfaceVariant: p.muted,
        );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      brightness: brightness,
    );
    // Same fonts as the design: Inter for UI text, Plus Jakarta Sans for headings, Noto Sans
    // Devanagari for Hindi/Marathi. Bundled in assets/fonts (pubspec) as real families with one file
    // per weight, so any fontWeight picks the matching file instead of a synthesized bold.
    const devanagari = 'Noto Sans Devanagari';
    const display = 'Plus Jakarta Sans';
    final text = base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: p.ink,
      displayColor: p.ink,
    );
    TextStyle? body(TextStyle? s, {FontWeight? weight, double? spacing}) =>
        s?.copyWith(
          fontFamilyFallback: [devanagari],
          fontWeight: weight,
          letterSpacing: spacing,
        );
    TextStyle? head(
      TextStyle? s, {
      FontWeight weight = FontWeight.w800,
      double? spacing,
    }) => s?.copyWith(
      fontFamily: display,
      fontFamilyFallback: [devanagari],
      fontWeight: weight,
      letterSpacing: spacing,
    );
    final textTheme = text.copyWith(
      displayLarge: head(text.displayLarge, spacing: -1.5),
      displayMedium: head(text.displayMedium, spacing: -1.2),
      displaySmall: head(text.displaySmall, spacing: -1.0),
      headlineLarge: head(text.headlineLarge, spacing: -0.8),
      headlineMedium: head(text.headlineMedium, spacing: -0.6),
      headlineSmall: head(
        text.headlineSmall,
        weight: FontWeight.w700,
        spacing: -0.3,
      ),
      titleLarge: head(text.titleLarge, weight: FontWeight.w700, spacing: -0.2),
      titleMedium: body(text.titleMedium, weight: FontWeight.w600),
      titleSmall: body(text.titleSmall, weight: FontWeight.w600),
      bodyLarge: body(text.bodyLarge),
      bodyMedium: body(text.bodyMedium),
      bodySmall: body(text.bodySmall),
      labelLarge: body(text.labelLarge, weight: FontWeight.w600),
      labelMedium: body(text.labelMedium, weight: FontWeight.w500),
      labelSmall: body(text.labelSmall, weight: FontWeight.w700, spacing: 1.4),
    );
    const pill = StadiumBorder();
    return base.copyWith(
      textTheme: textTheme,
      extensions: [p],
      scaffoldBackgroundColor: p.background,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: p.glass,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.line),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.line, thickness: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight ? const Color(0xFFFFFCFA) : const Color(0xFF2A1D25),
        labelStyle: TextStyle(color: p.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.rose, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.rose,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: pill,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          backgroundColor: p.glass,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          side: BorderSide(color: p.line),
          shape: pill,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.rose, shape: pill),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: isLight ? Colors.white : const Color(0xFF2A1D25),
        selectedColor: p.roseSoft,
        side: BorderSide(color: p.line),
        shape: const StadiumBorder(),
        labelStyle: textTheme.bodyMedium?.copyWith(height: 1.35),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: p.muted, width: 1.4),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.rose,
        linearTrackColor: p.roseSoft,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isLight ? Colors.white : const Color(0xFF241820),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
      // Toast: a plum pill floating at the bottom.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isLight ? p.ink : const Color(0xFFF7EDF1),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isLight ? Colors.white : p.background,
        ),
        shape: const StadiumBorder(),
        insetPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      ),
    );
  }
}

/// Risk level -> colours from the theme (never hard-coded in widgets).
extension RiskColors on ColorScheme {
  Color riskColor(String level) => switch (level) {
    'urgent' => error,
    'high' => tertiary,
    _ => secondary,
  };

  Color riskContainer(String level) => switch (level) {
    'urgent' => errorContainer,
    'high' => tertiaryContainer,
    _ =>
      brightness == Brightness.light
          ? const Color(0xFFE6F4F1)
          : const Color(0xFF16302C),
  };

  Color onRiskContainer(String level) => switch (level) {
    'urgent' => onErrorContainer,
    'high' => onTertiaryContainer,
    _ =>
      brightness == Brightness.light
          ? const Color(0xFF14605A)
          : const Color(0xFFB4EDE5),
  };
}
