import 'package:flutter/material.dart';

import 'tokens.dart';

/// Monochrome base, one accent. Every value here that carries text was checked
/// against #FFFFFF for WCAG AA; the disabled grey sits at 3.7:1, matching its
/// dark-theme counterpart.
PuzzleTokens lightTokens(Color accent) => PuzzleTokens(
      surface: const Color(0xFFFFFFFF),
      surfaceRaised: const Color(0xFFF6F6F7),
      board: const Color(0xFFFFFFFF),
      gridLine: const Color(0xFFDCDCE0),
      gridLineStrong: const Color(0xFF8E8E96),
      clueWall: const Color(0xFF8E8E96),
      cellFilled: const Color(0xFF1A1A1C),
      cellEmpty: const Color(0xFFFFFFFF),
      textPrimary: const Color(0xFF1A1A1C),
      textSecondary: const Color(0xFF5A5A60),
      textDisabled: const Color(0xFF85858B),
      accent: accent,
      accentMuted: accent.withValues(alpha: 0.14),
      error: const Color(0xFFB3261E),
      success: const Color(0xFF1F6B3B),
      // §2.5 bimodal rule: board state sits at 1.0-1.35:1 and content at
      // 12-21:1, with nothing in between. Both washes are computed, not eyed.
      peerWash: const Color(0xFFEDF1F9), // 1.13:1 on #FFFFFF
      pressWash: const Color(0xFFE4E8F2), // 1.23:1 on #FFFFFF
      starFilled: const Color(0xFFB07C05), // 3.66:1 on #FFFFFF (graphic AA 3:1)
      starEmpty: const Color(0xFFC9C9D1), // 1.65:1 on #FFFFFF
      celebrationCard: const Color(0xFFFFFFFF),
      chromeShadow: const Color(0x2E000000),
      successSurface: const Color(0xFFE7F4EC), // 1.13:1 on #FFFFFF
      onSuccessSurface: const Color(0xFF14532D), // 8.05:1 on successSurface
      scrim: const Color(0x66000000),
    );

ThemeData lightTheme(Color accent) {
  final t = lightTokens(accent);
  return _build(t, Brightness.light);
}

ThemeData buildTheme(PuzzleTokens t, Brightness brightness) =>
    _build(t, brightness);

ThemeData _build(PuzzleTokens t, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: t.accent,
    brightness: brightness,
  ).copyWith(
    surface: t.surface,
    primary: t.accent,
    error: t.error,
    onSurface: t.textPrimary,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.surface,
    fontFamily: Type.family,
    extensions: [t],
    appBarTheme: AppBarTheme(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: t.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: t.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.mediumAll,
        side: BorderSide(color: t.gridLine),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: t.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shape: const RoundedRectangleBorder(borderRadius: Radii.mediumAll),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.medium)),
      ),
    ),
    dividerTheme: DividerThemeData(color: t.gridLine, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      textColor: t.textPrimary,
      iconColor: t.textSecondary,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.accent : t.textDisabled,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.accentMuted : t.gridLine,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: t.accent,
      inactiveTrackColor: t.gridLine,
      thumbColor: t.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: t.accent,
      linearTrackColor: t.gridLine,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: t.accent,
      unselectedLabelColor: t.textSecondary,
      indicatorColor: t.accent,
      dividerColor: t.gridLine,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: t.accent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: t.accent,
        foregroundColor: brightness == Brightness.dark
            ? const Color(0xFF121212)
            : const Color(0xFFFFFFFF),
        shape: const RoundedRectangleBorder(borderRadius: Radii.mediumAll),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: t.textPrimary,
        side: BorderSide(color: t.gridLineStrong),
        shape: const RoundedRectangleBorder(borderRadius: Radii.mediumAll),
      ),
    ),
    textTheme: (brightness == Brightness.dark
            ? Typography.material2021().white
            : Typography.material2021().black)
        .apply(
      bodyColor: t.textPrimary,
      displayColor: t.textPrimary,
      fontFamily: Type.family,
    ),
  );
}
