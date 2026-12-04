import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:daily_drop/core/models/preferences_model.dart';

class DailyDropColors {
  // Brand Futuristic Palette (matches Figma concept)
  static const Color ceramicBg = Color(0xFFFFFFFF);
  static const Color ceramicSurface = Color(0xFFF8FAFC);
  static const Color ceramicBorder = Color(0xFFE2E8F0);

  static const Color obsidianBg = Color(0xFF060A13);
  static const Color obsidianSurface = Color(0xFF0E1628);
  static const Color obsidianBorder = Color(0xFF1E293B);

  static const Color amoledBg = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF0A0D16);
  static const Color amoledBorder = Color(0xFF181C26);

  static const Color electricSky = Color(0xFF0EA5E9);
  static const Color electricSkyLight = Color(0xFF38BDF8);
  static const Color neuralIndigo = Color(0xFF6366F1);
  static const Color signalGreen = Color(0xFF10B981);
  static const Color coralRose = Color(0xFFF43F5E);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [electricSky, neuralIndigo],
  );
}

class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.elevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
    required this.isLight,
  });

  final Color background;
  final Color surface;
  final Color elevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;
  final bool isLight;

  static const light = AppPalette(
    background: DailyDropColors.ceramicBg,
    surface: DailyDropColors.ceramicSurface,
    elevated: Color(0xFFF1F5F9),
    border: DailyDropColors.ceramicBorder,
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    accent: Color(0xFF0284C7),
    accentSoft: Color(0xFFEFF6FF),
    accentBorder: Color(0xFFBAE6FD),
    isLight: true,
  );

  static const dark = AppPalette(
    background: DailyDropColors.obsidianBg,
    surface: DailyDropColors.obsidianSurface,
    elevated: Color(0xFF15223B),
    border: DailyDropColors.obsidianBorder,
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF64748B),
    accent: DailyDropColors.electricSkyLight,
    accentSoft: Color(0xFF0F1E36),
    accentBorder: Color(0xFF1E3A5F),
    isLight: false,
  );

  static const amoled = AppPalette(
    background: DailyDropColors.amoledBg,
    surface: DailyDropColors.amoledSurface,
    elevated: Color(0xFF121622),
    border: DailyDropColors.amoledBorder,
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF64748B),
    accent: DailyDropColors.electricSkyLight,
    accentSoft: Color(0xFF0A192C),
    accentBorder: Color(0xFF1E3A5F),
    isLight: false,
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? elevated,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentSoft,
    Color? accentBorder,
    bool? isLight,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentBorder: accentBorder ?? this.accentBorder,
      isLight: isLight ?? this.isLight,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentBorder: Color.lerp(accentBorder, other.accentBorder, t)!,
      isLight: t < 0.5 ? isLight : other.isLight,
    );
  }
}

extension ThemePaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  static ThemeData build(AppThemeMode mode) {
    final palette = switch (mode) {
      AppThemeMode.light => AppPalette.light,
      AppThemeMode.dark => AppPalette.dark,
      AppThemeMode.amoled => AppPalette.amoled,
    };

    final brightness =
        palette.isLight ? Brightness.light : Brightness.dark;
    final baseText = GoogleFonts.interTextTheme(
      palette.isLight ? ThemeData.light().textTheme : ThemeData.dark().textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: palette.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: DailyDropColors.electricSky,
        brightness: brightness,
        surface: palette.surface,
      ),
      textTheme: baseText.copyWith(
        headlineMedium: GoogleFonts.spaceGrotesk(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: palette.textPrimary,
        ),
        headlineSmall: GoogleFonts.spaceGrotesk(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 1.24,
          color: palette.textPrimary,
        ),
        titleMedium: GoogleFonts.spaceGrotesk(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 14,
          height: 1.5,
          color: palette.textSecondary,
        ),
        labelSmall: GoogleFonts.jetBrainsMono(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: palette.textMuted,
        ),
      ),
      extensions: [palette],
    );
  }
}

