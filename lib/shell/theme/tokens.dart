import 'package:flutter/material.dart';

/// Semantic tokens (§10). Game modules must read colours from here and never
/// hardcode one, so a module written today still themes correctly when the
/// palette changes.
@immutable
class PuzzleTokens extends ThemeExtension<PuzzleTokens> {
  final Color surface;
  final Color surfaceRaised;
  final Color board;
  final Color gridLine;
  final Color gridLineStrong;
  final Color cellFilled;
  final Color cellEmpty;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color accent;
  final Color accentMuted;
  final Color error;
  final Color success;

  const PuzzleTokens({
    required this.surface,
    required this.surfaceRaised,
    required this.board,
    required this.gridLine,
    required this.gridLineStrong,
    required this.cellFilled,
    required this.cellEmpty,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.accent,
    required this.accentMuted,
    required this.error,
    required this.success,
  });

  static PuzzleTokens of(BuildContext context) =>
      Theme.of(context).extension<PuzzleTokens>()!;

  @override
  PuzzleTokens copyWith({
    Color? surface,
    Color? surfaceRaised,
    Color? board,
    Color? gridLine,
    Color? gridLineStrong,
    Color? cellFilled,
    Color? cellEmpty,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    Color? accent,
    Color? accentMuted,
    Color? error,
    Color? success,
  }) =>
      PuzzleTokens(
        surface: surface ?? this.surface,
        surfaceRaised: surfaceRaised ?? this.surfaceRaised,
        board: board ?? this.board,
        gridLine: gridLine ?? this.gridLine,
        gridLineStrong: gridLineStrong ?? this.gridLineStrong,
        cellFilled: cellFilled ?? this.cellFilled,
        cellEmpty: cellEmpty ?? this.cellEmpty,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textDisabled: textDisabled ?? this.textDisabled,
        accent: accent ?? this.accent,
        accentMuted: accentMuted ?? this.accentMuted,
        error: error ?? this.error,
        success: success ?? this.success,
      );

  @override
  PuzzleTokens lerp(ThemeExtension<PuzzleTokens>? other, double t) {
    if (other is! PuzzleTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return PuzzleTokens(
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      board: c(board, other.board),
      gridLine: c(gridLine, other.gridLine),
      gridLineStrong: c(gridLineStrong, other.gridLineStrong),
      cellFilled: c(cellFilled, other.cellFilled),
      cellEmpty: c(cellEmpty, other.cellEmpty),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textDisabled: c(textDisabled, other.textDisabled),
      accent: c(accent, other.accent),
      accentMuted: c(accentMuted, other.accentMuted),
      error: c(error, other.error),
      success: c(success, other.success),
    );
  }
}

/// §10 requires light- and dark-theme accent variants rather than one shared
/// value, because a single hue cannot pass AA against both #FFFFFF and #121212.
class AccentOption {
  final String id;
  final String label;
  final Color light;
  final Color dark;

  const AccentOption(this.id, this.label, this.light, this.dark);

  Color forBrightness(Brightness b) => b == Brightness.dark ? dark : light;
}

abstract final class Accents {
  static const options = <AccentOption>[
    AccentOption('indigo', 'Indigo', Color(0xFF2F55C4), Color(0xFF93AEF7)),
    AccentOption('teal', 'Teal', Color(0xFF11635F), Color(0xFF5CCFC4)),
    AccentOption('plum', 'Plum', Color(0xFF7A3391), Color(0xFFD09BE3)),
    AccentOption('rust', 'Rust', Color(0xFF9E4318), Color(0xFFEE9668)),
    AccentOption('forest', 'Forest', Color(0xFF2B6330), Color(0xFF7FC788)),
    AccentOption('graphite', 'Graphite', Color(0xFF4A4A4A), Color(0xFFB4B4B4)),
  ];

  static const fallback = 'indigo';

  static AccentOption byId(String id) =>
      options.firstWhere((a) => a.id == id, orElse: () => options.first);
}

/// Spacing scale. §10 forbids decorative flourish, so the scale is short.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class Radii {
  /// §10: no rounded corners above 8px.
  static const double small = 4;
  static const double medium = 8;
  static const BorderRadius smallAll = BorderRadius.all(Radius.circular(small));
  static const BorderRadius mediumAll =
      BorderRadius.all(Radius.circular(medium));
}

/// One type family throughout, self-hosted (§10). Null means the platform
/// default until the family in §14 is chosen and bundled; every reference goes
/// through here so swapping it is a one-line change.
abstract final class Type {
  static const String? family = null;

  /// Required for grids and timers so digits do not jitter.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle timer = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    fontFeatures: tabular,
  );

  static const TextStyle cellDigit = TextStyle(
    fontFamily: family,
    fontWeight: FontWeight.w500,
    fontFeatures: tabular,
  );
}
