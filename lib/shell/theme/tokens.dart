import 'package:flutter/material.dart';

/// Semantic tokens (§10). Game modules must read colours from here and never
/// hardcode one, so a module written today still themes correctly when the
/// palette changes.
///
/// Adding a field here means adding it to THREE places: the constructor,
/// [copyWith] and [lerp]. Both of the latter are exhaustive by hand and a
/// missed field is a silent theming bug that only shows during a light/dark
/// transition (VISUAL_BAR §0.2).
@immutable
class PuzzleTokens extends ThemeExtension<PuzzleTokens> {
  final Color surface;
  final Color surfaceRaised;
  final Color board;
  final Color gridLine;
  final Color gridLineStrong;

  /// Fill of a Kakuro wall / clue cell. Equal to [gridLineStrong] in light;
  /// darker in dark theme so the light clue sums drawn on it clear AA (the
  /// sums are the puzzle, so their contrast is not optional).
  final Color clueWall;
  final Color cellFilled;
  final Color cellEmpty;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color accent;
  final Color accentMuted;
  final Color error;
  final Color success;

  // --- board state washes (VISUAL_BAR §2.5, §4.27, §4.28) -------------------
  // Contrast on a play surface is bimodal: content is 12-21:1 and state is
  // 1.0-1.2:1, with NOTHING between 1.4:1 and 6:1. Both of these sit in the
  // quiet band deliberately. Do not "strengthen" them.

  /// The quiet second tier of selection - row/column/box peers, the active
  /// word run, the active clue line. 1.13:1 on the light board, 1.10:1 on the
  /// dark board. The loud first tier is a solid [accent] fill.
  final Color peerWash;

  /// Press-down fill for a board cell or a pad key. Fill change only, no
  /// scale, no elevation, no ripple (§4.29). 1.23:1 light / 1.17:1 dark.
  final Color pressWash;

  // --- celebration + chrome (VISUAL_BAR §4.2) ------------------------------

  /// Earned star, on surfaces with no game context (settings, summaries).
  /// LEVEL SELECT MUST USE THE GAME'S IDENTITY INK INSTEAD (§4.1.7) -
  /// amber-for-everyone is called out there as a reject.
  final Color starFilled;

  /// Unearned star. On a game field use [GameIdentity.onFieldMuted] instead.
  final Color starEmpty;

  /// The card the player's finished board is handed back on (§4.13).
  /// White in light, [surfaceRaised] in dark.
  final Color celebrationCard;

  /// The one shadow in the app that is allowed to cast (§5.1). Feed it to
  /// [Elevation.card] / [Elevation.hard]; never build a BoxShadow colour by
  /// hand.
  final Color chromeShadow;

  /// A calm "this went well" panel for chrome - completion stat blocks, a
  /// solved-tier banner. Chrome only; never a board fill.
  final Color successSurface;

  /// The only ink permitted on [successSurface]. 8.05:1 light / 7.78:1 dark.
  final Color onSuccessSurface;

  /// Backdrop dim behind a sheet or dialog. The completion surface floods with
  /// a game field instead and does not use this.
  final Color scrim;

  const PuzzleTokens({
    required this.surface,
    required this.surfaceRaised,
    required this.board,
    required this.gridLine,
    required this.gridLineStrong,
    required this.clueWall,
    required this.cellFilled,
    required this.cellEmpty,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.accent,
    required this.accentMuted,
    required this.error,
    required this.success,
    required this.peerWash,
    required this.pressWash,
    required this.starFilled,
    required this.starEmpty,
    required this.celebrationCard,
    required this.chromeShadow,
    required this.successSurface,
    required this.onSuccessSurface,
    required this.scrim,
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
    Color? clueWall,
    Color? cellFilled,
    Color? cellEmpty,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    Color? accent,
    Color? accentMuted,
    Color? error,
    Color? success,
    Color? peerWash,
    Color? pressWash,
    Color? starFilled,
    Color? starEmpty,
    Color? celebrationCard,
    Color? chromeShadow,
    Color? successSurface,
    Color? onSuccessSurface,
    Color? scrim,
  }) =>
      PuzzleTokens(
        surface: surface ?? this.surface,
        surfaceRaised: surfaceRaised ?? this.surfaceRaised,
        board: board ?? this.board,
        gridLine: gridLine ?? this.gridLine,
        gridLineStrong: gridLineStrong ?? this.gridLineStrong,
        clueWall: clueWall ?? this.clueWall,
        cellFilled: cellFilled ?? this.cellFilled,
        cellEmpty: cellEmpty ?? this.cellEmpty,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textDisabled: textDisabled ?? this.textDisabled,
        accent: accent ?? this.accent,
        accentMuted: accentMuted ?? this.accentMuted,
        error: error ?? this.error,
        success: success ?? this.success,
        peerWash: peerWash ?? this.peerWash,
        pressWash: pressWash ?? this.pressWash,
        starFilled: starFilled ?? this.starFilled,
        starEmpty: starEmpty ?? this.starEmpty,
        celebrationCard: celebrationCard ?? this.celebrationCard,
        chromeShadow: chromeShadow ?? this.chromeShadow,
        successSurface: successSurface ?? this.successSurface,
        onSuccessSurface: onSuccessSurface ?? this.onSuccessSurface,
        scrim: scrim ?? this.scrim,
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
      clueWall: c(clueWall, other.clueWall),
      cellFilled: c(cellFilled, other.cellFilled),
      cellEmpty: c(cellEmpty, other.cellEmpty),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textDisabled: c(textDisabled, other.textDisabled),
      accent: c(accent, other.accent),
      accentMuted: c(accentMuted, other.accentMuted),
      error: c(error, other.error),
      success: c(success, other.success),
      peerWash: c(peerWash, other.peerWash),
      pressWash: c(pressWash, other.pressWash),
      starFilled: c(starFilled, other.starFilled),
      starEmpty: c(starEmpty, other.starEmpty),
      celebrationCard: c(celebrationCard, other.celebrationCard),
      chromeShadow: c(chromeShadow, other.chromeShadow),
      successSurface: c(successSurface, other.successSurface),
      onSuccessSurface: c(onSuccessSurface, other.onSuccessSurface),
      scrim: c(scrim, other.scrim),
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

/// One game's identity colour (VISUAL_BAR §2.2).
///
/// Same shape as [AccentOption] and for the same reason: [inkLight] and
/// [inkDark] are separate hues because one hue cannot clear AA against both
/// #FFFFFF and #121212. Identity is not the same thing as accent - the
/// player's chosen accent still governs interactive chrome (buttons, switches,
/// focus, selection); the identity colour answers "which game am I looking at"
/// and "which colour floods the celebration".
///
/// These are theme-independent constants, which is why they live in a const
/// table beside [Accents] rather than inside [PuzzleTokens]: [field] is
/// identical in light and dark, because a flat field is not text.
@immutable
class GameIdentity {
  /// Matches `GameModule.id` in lib/shell/registry/registry.dart.
  final String id;
  final String label;

  /// Identity as text/outline on light surfaces. AA >= 4.5:1 on #FFFFFF and
  /// #F6F6F7.
  final Color inkLight;

  /// Same job on dark surfaces. AA >= 4.5:1 on #121212 and #1E1E20.
  final Color inkDark;

  /// The flat identity colour. Large areas only - home tile, level-select
  /// fill, celebration flood. Never a hairline, never text.
  final Color field;

  /// The only ink permitted on top of [field]. AA >= 4.5:1 against it.
  final Color onField;

  /// The celebration sunburst ray for this field (§2.4). Every one of these
  /// sits between 1.10:1 and 1.35:1 against its own [field] - above 1.4:1 it
  /// reads as a pinwheel, below 1.06:1 it is not worth drawing.
  final Color sunburstRay;

  const GameIdentity({
    required this.id,
    required this.label,
    required this.inkLight,
    required this.inkDark,
    required this.field,
    required this.onField,
    required this.sunburstRay,
  });

  Color ink(Brightness b) => b == Brightness.dark ? inkDark : inkLight;

  Color inkOf(BuildContext context) => ink(Theme.of(context).brightness);

  /// [onField] softened for a secondary mark on the field - an unearned star,
  /// a caption under a tile label. Lands about 1.8:1 on the field, i.e.
  /// present but clearly subordinate. Use this instead of inventing an
  /// opacity.
  Color get onFieldMuted => onField.withValues(alpha: 0.30);

  /// The confetti set that is actually visible on this game's [field] (§2.3).
  /// Gold and Cyan are light fields and get the deep set; the other five get
  /// the pale set. Every entry clears 2.5:1 against [field].
  List<Color> get confetti => Celebration.confettiFor(field);

  /// True for the two light fields (Gold, Cyan). Drives confetti choice and
  /// anything else that must flip polarity on the celebration surface.
  bool get isLightField => Celebration.isLightField(field);
}

/// The seven game identities, keyed by module id (§2.2).
///
/// Deliberate hue spread - gold, cyan, violet, green, crimson, orange, blue -
/// with no two adjacent on the wheel. A critic must be able to name the game
/// from the tile colour alone with the label covered.
abstract final class GameIdentities {
  static const sudoku = GameIdentity(
    id: 'sudoku',
    label: 'Gold',
    inkLight: Color(0xFF7A5200), // 6.92 / 6.41
    inkDark: Color(0xFFF5C24A), // 11.33 / 10.06
    field: Color(0xFFF5B921),
    onField: Color(0xFF101014), // 10.71
    sunburstRay: Color(0xFFFFC943), // 1.16
  );

  static const wordsearch = GameIdentity(
    id: 'wordsearch',
    label: 'Cyan',
    inkLight: Color(0xFF0B6472), // 6.82 / 6.31
    inkDark: Color(0xFF6FD6E6), // 11.09 / 9.86
    field: Color(0xFF4FCDE0),
    onField: Color(0xFF101014), // 10.07
    sunburstRay: Color(0xFF63D8E9), // 1.13
  );

  static const nonogram = GameIdentity(
    id: 'nonogram',
    label: 'Violet',
    inkLight: Color(0xFF5B4BC4), // 6.46 / 5.99
    inkDark: Color(0xFFA79BF0), // 7.66 / 6.81
    field: Color(0xFF6E61C6),
    onField: Color(0xFFFFFFFF), // 5.01
    sunburstRay: Color(0xFF7D70D6), // 1.23
  );

  static const kakuro = GameIdentity(
    id: 'kakuro',
    label: 'Green',
    inkLight: Color(0xFF24713F), // 5.98 / 5.54
    inkDark: Color(0xFF6FC98A), // 9.28 / 8.24
    field: Color(0xFF2A7C4C),
    onField: Color(0xFFFFFFFF), // 5.14
    sunburstRay: Color(0xFF328A56), // 1.20
  );

  /// Minesweeper's board is the classic light-grey field of covered cells with
  /// a RED mine — that is the launcher-icon tile too, so the identity matches
  /// it: an Ash-grey light field with a dark ink (like Gold and Cyan). The red
  /// stays as the identity ink, the colour of the mine itself.
  static const minesweeper = GameIdentity(
    id: 'minesweeper',
    label: 'Ash',
    inkLight: Color(0xFFB3122B), // red mine, 6.9 on #FFFFFF
    inkDark: Color(0xFFFF8A92), // 8.3 on #121212
    field: Color(0xFFD7DAE0),
    onField: Color(0xFF101014), // dark ink on the light field, ~14:1
    sunburstRay: Color(0xFFC2C6CE), // 1.23 vs the grey field
  );

  static const cryptogram = GameIdentity(
    id: 'cryptogram',
    label: 'Orange',
    inkLight: Color(0xFFA8480A), // 5.84 / 5.41
    inkDark: Color(0xFFF29A5C), // 8.52 / 7.57
    field: Color(0xFFC74A0B),
    onField: Color(0xFFFFFFFF), // 4.76
    sunburstRay: Color(0xFFD85614), // 1.19
  );

  static const jigsaw = GameIdentity(
    id: 'jigsaw',
    label: 'Blue',
    inkLight: Color(0xFF2450B8), // 7.21 / 6.67
    inkDark: Color(0xFF8FB0F5), // 8.65 / 7.68
    field: Color(0xFF2563C9),
    onField: Color(0xFFFFFFFF), // 5.67
    sunburstRay: Color(0xFF2E70D8), // 1.19
  );

  /// Connect Four's board is classic blue (blue is already Jigsaw's), and its
  /// checkers are the traditional red and yellow — so the identity tile must
  /// avoid all three, and especially red, to stay legible against the pieces.
  /// Its identity is Grape: distinct from Nonogram's cooler Violet with the
  /// label covered (§2.2). The in-game board colour is the player's to choose
  /// anyway; this is the home tile, the app-bar brand and the launcher icon.
  static const connectfour = GameIdentity(
    id: 'connectfour',
    label: 'Grape',
    inkLight: Color(0xFF713BA8), // 7.2 on #FFFFFF
    inkDark: Color(0xFFC2A0E6), // 8.2 on #121212
    field: Color(0xFF7B3FB0),
    onField: Color(0xFFFFFFFF), // 6.57
    sunburstRay: Color(0xFF8B4FC0), // 1.25
  );

  /// Othello's felt is the classic green, and that is the launcher-icon tile
  /// too, so the identity matches it. Kakuro also owns a green, so the two sit
  /// apart in the home order (§2.2) rather than being forced to different hues.
  static const othello = GameIdentity(
    id: 'othello',
    label: 'Felt',
    inkLight: Color(0xFF157040), // ~5.6 on #FFFFFF
    inkDark: Color(0xFF5AC98A), // ~9 on #121212
    field: Color(0xFF157A45),
    onField: Color(0xFFFFFFFF), // 5.40
    sunburstRay: Color(0xFF1E8A50), // 1.23 vs the felt field
  );

  /// Home-screen order, matching `installedModules`. Ordered so no two
  /// adjacent tiles share a hue family — the two greens (Kakuro, Othello) and
  /// the two violets (Nonogram, Connect Four) are spread apart, and the three
  /// light fields (Gold, Ash, Cyan) are distributed rather than clumped.
  static const all = <GameIdentity>[
    sudoku, // gold
    nonogram, // violet
    kakuro, // green
    cryptogram, // orange
    jigsaw, // blue
    minesweeper, // ash grey
    othello, // felt green
    connectfour, // grape
    wordsearch, // cyan
  ];

  /// Used when a module id has no identity - the two retired fixtures
  /// (`tapcount`, `notejar`) reach this. Never null, so no call site needs a
  /// hardcoded fallback colour.
  static const fallback = GameIdentity(
    id: '_fallback',
    label: 'Graphite',
    inkLight: Color(0xFF4A4A4A),
    inkDark: Color(0xFFB4B4B4),
    field: Color(0xFF4A4A4A),
    onField: Color(0xFFFFFFFF),
    sunburstRay: Color(0xFF565656),
  );

  static GameIdentity byId(String id) =>
      all.firstWhere((g) => g.id == id, orElse: () => fallback);
}

/// Celebration palette (VISUAL_BAR §2.3, §2.4).
///
/// Theme-independent by design: the completion surface floods with a game
/// [GameIdentity.field], which is the same colour in both themes, so the
/// confetti drawn on it must be too.
abstract final class Celebration {
  /// Pastel set, sampled from the reference win screens. Lighter than the
  /// field, not more saturated than it. Valid on the five dark fields
  /// (violet, green, crimson, orange, blue) where the worst case is 2.65:1.
  /// INVISIBLE ON GOLD AND CYAN (1.01:1) - do not use it there.
  static const confettiPale = <Color>[
    Color(0xFFFFB3C6), // pink
    Color(0xFFFFE04D), // yellow
    Color(0xFF9DEFC4), // mint
    Color(0xFFCBB6FF), // lavender
    Color(0xFFDDE9F7), // ice
    Color(0xFF8FE38C), // lime
  ];

  /// Deep set, for the two light fields (Gold, Cyan). Worst case 2.77:1 on
  /// gold, 2.61:1 on cyan - both clear the 2.5:1 floor.
  static const confettiDeep = <Color>[
    Color(0xFF2B2B33), // charcoal
    Color(0xFFD6294A), // red
    Color(0xFF6E4BD6), // violet
    Color(0xFF2563C9), // blue
    Color(0xFF1F6B3B), // green
    Color(0xFF93297E), // plum
  ];

  /// Above this relative luminance a field is "light" and needs
  /// [confettiDeep]. Gold is 0.542 and Cyan 0.507; the next field down is
  /// Orange at 0.171, so the threshold has a wide margin either side.
  static const double lightFieldLuminance = 0.35;

  static bool isLightField(Color field) =>
      field.computeLuminance() > lightFieldLuminance;

  /// The confetti set that is actually visible on [field]. Every returned
  /// colour clears the 2.5:1 rule.
  static List<Color> confettiFor(Color field) =>
      isLightField(field) ? confettiDeep : confettiPale;

  /// Every confetti colour must clear this against the field it is drawn on.
  /// A screenshot of the Sudoku win with pale confetti on gold is an automatic
  /// reject, so this is worth asserting in a test.
  static const double confettiMinContrast = 2.5;

  /// Legal band for a sunburst ray against its field (§2.4). Below is not
  /// worth drawing; above reads as a discount-store banner.
  static const double sunburstMinContrast = 1.10;
  static const double sunburstMaxContrast = 1.35;
}

/// Non-colour geometry for the confetti burst (§4.15, §4.16, §4.25).
///
/// Hand-rolled: no confetti package, no Lottie, no Rive. A CustomPainter and
/// one AnimationController.
abstract final class ConfettiSpec {
  /// Rectangles only. Never circles, never stars, never ribbons, never emoji.
  static const double width = 5;
  static const double height = 8;

  /// Everyday level completion.
  static const int countMin = 40;
  static const int countMax = 60;
  static const int count = 50;

  /// Milestone only - last level of a tier, first three-star on a tier.
  /// Nothing gets a second wave.
  static const int milestoneCountMin = 90;
  static const int milestoneCountMax = 120;
  static const int milestoneCount = 100;

  /// A milestone may fire a second emitter this far off the first, in degrees.
  /// An everyday completion uses one emitter.
  static const double milestoneEmitterSpreadDegrees = 25;

  /// Fixed seed, so the burst is identical every run and reviewable from a
  /// screenshot. Particles are seeded once in initState - never in paint().
  static const int seed = 0x5EEDCAFE;

  /// Gravity is an acceleration, so vertical displacement is quadratic in the
  /// normalised t. Linear dy makes confetti drift instead of fall.
  static const double gravity = 2.2;

  /// Initial upward impulse as a fraction of the emit height.
  static const double launchImpulse = 0.35;

  /// Horizontal drift range, as a fraction of the surface width, per particle.
  static const double drift = 0.28;

  /// Rotation range in full turns over the particle's life.
  static const double spinTurns = 2.5;
}

/// Non-colour geometry for the celebration sunburst (§2.4, §4.12).
///
/// The single permitted gradient-shaped thing in the entire app, and it is a
/// wedge fan, not a linear ramp.
abstract final class SunburstSpec {
  /// Alternating wedges. Measured 36-40 in the reference.
  static const int wedges = 38;

  /// Centre, as a fraction of the surface, slightly above the card.
  static const double centerXFraction = 0.5;
  static const double centerYFraction = 0.38;

  /// Ray length as a multiple of the surface diagonal, so the fan always
  /// overruns the frame and never shows its own rim.
  static const double radiusFactor = 1.2;

  /// Degrees of rotation over [Motion.confetti], when motion is on. Zero under
  /// reduce motion - the fan is still painted, it just does not turn (§3.5.3).
  static const double rotationDegrees = 6;
}

/// Motion tokens (VISUAL_BAR §3). Real values, no magic numbers at call sites.
///
/// `Cubic` in Flutter permits y outside [0,1], so the overshoot curves below
/// are legal as written and need no package.
abstract final class Motion {
  // --- durations (§3.1) ----------------------------------------------------

  /// Press-down / press-up state.
  static const Duration press = Duration(milliseconds: 90);

  /// Correct-entry squash-settle.
  static const Duration settle = Duration(milliseconds: 160);

  /// Selection moving cell to cell.
  static const Duration traverse = Duration(milliseconds: 200);

  /// One element arriving.
  static const Duration enter = Duration(milliseconds: 300);

  /// Card / sheet / panel arriving.
  static const Duration panel = Duration(milliseconds: 500);

  /// Time or star tally counting.
  static const Duration countUp = Duration(milliseconds: 800);

  /// Full particle life.
  static const Duration confetti = Duration(milliseconds: 2400);

  /// Everything leaving. Uniformly half the entrance.
  static const Duration exit = Duration(milliseconds: 300);

  // --- curves (§3.2) -------------------------------------------------------

  /// Easing.standard - everyday.
  static const Cubic standard = Cubic(0.20, 0.00, 0.00, 1.00);

  /// Easing.emphasizedDecelerate - arriving.
  static const Cubic enterC = Cubic(0.05, 0.70, 0.10, 1.00);

  /// Easing.emphasizedAccelerate - leaving.
  static const Cubic exitC = Cubic(0.30, 0.00, 0.80, 0.15);

  /// The house overshoot. Peaks around 1.15 at roughly 60% of the duration.
  static const Cubic pop = Cubic(0.23, 1.56, 0.57, 1.24);

  /// Squash-settle. Cubic(0.215, 0.61, 0.355, 1.0).
  static const Cubic settleC = Curves.easeOutCubic;

  /// Confetti descent and alpha. Alpha fades linearly across the WHOLE life -
  /// a late cliff-fade pulls the eye back exactly when you want it gone.
  static const Curve fall = Curves.linear;

  /// House limit for overshoot peak. Anything above [overshootMax] reads as a
  /// mobile-game reward chest. `Curves.elasticOut` and `Curves.bounceOut` are
  /// banned outright - multiple visible bounces is the hundredth-level failure
  /// in one line of code.
  static const double overshootMin = 1.10;
  static const double overshootPeak = 1.15;
  static const double overshootMax = 1.20;

  /// Squash-settle keyframes for a correct entry (§4.30): scaleY runs
  /// [squashPeak] -> [squashDip] -> 1.0 over [settle]. No colour flash, no
  /// particle, no scale on the cell itself.
  static const double squashPeak = 1.18;
  static const double squashDip = 0.94;

  // --- celebration timeline (§3.3) -----------------------------------------
  // t = 0 is the frame the completion surface mounts. Every one of these is a
  // token so no call site writes a literal millisecond.

  /// Pre-beat stillness. The board is frozen and nothing moves. A beat of
  /// stillness makes the burst land harder.
  static const Duration beatPreBeat = Duration(milliseconds: 70);

  /// Field floods / backdrop dims. `standard`.
  static const Duration beatFlood = Duration(milliseconds: 70);
  static const Duration floodDuration = Duration(milliseconds: 400);

  /// Solved-board card arrives, from scale [cardEnterScale] and translateY
  /// [cardEnterOffsetY]. `panel` / `enterC`.
  static const Duration beatCard = Duration(milliseconds: 180);
  static const double cardEnterScale = 0.92;
  static const double cardEnterOffsetY = 24;

  /// Confetti burst - ONE emit, never re-emit. `confetti` / `fall`.
  static const Duration beatConfetti = Duration(milliseconds: 400);

  /// Headline word. `enter` / `enterC`.
  static const Duration beatHeadline = Duration(milliseconds: 520);

  /// PRIMARY BUTTON HIT-TESTABLE. Non-negotiable - the button is live at
  /// 650 ms while confetti runs to 2400 ms. Actionable before ornamental.
  static const Duration beatButton = Duration(milliseconds: 650);
  static const Duration buttonDuration = Duration(milliseconds: 250);

  /// Star 1. Stars 2 and 3 follow at [starStagger] each. `enter` / `pop`.
  static const Duration beatStar1 = Duration(milliseconds: 700);
  static const Duration starStagger = Duration(milliseconds: 220);

  /// Stat rows, from translateY [statsEnterOffsetY]. `panel` / `enterC`.
  static const Duration beatStats = Duration(milliseconds: 1450);
  static const double statsEnterOffsetY = 32;

  /// Total controller length for the celebration timeline. Tapping anywhere
  /// fast-forwards the controller to 1.0 rather than cancelling it, so a
  /// skipping player lands on the settled state and never a half-drawn one.
  static const Duration celebrationTotal = Duration(milliseconds: 2800);

  // --- reduce motion (§3.5) ------------------------------------------------

  /// True when the platform asks for reduced motion. Every controller in the
  /// app must consult this: construct with [Duration.zero] or set
  /// `.value = 1.0` before first paint, emit zero confetti particles, do not
  /// rotate the sunburst, draw stars at settled size, skip the board settle,
  /// and fire no haptic and no sound. Everything still reaches its END state,
  /// so a reduce-motion screenshot is identical to a settled full-motion one.
  static bool reduced(BuildContext context) =>
      MediaQuery.of(context).disableAnimations;

  /// [d], or [Duration.zero] under reduce motion. The one-line way to obey
  /// §3.5 at a call site:
  /// `AnimationController(duration: Motion.at(context, Motion.panel), ...)`.
  static Duration at(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// Fractional progress of a beat that starts at [start] and lasts [length],
  /// given a controller driven over [celebrationTotal]. Under reduce motion
  /// the controller sits at 1.0 from first paint, so every beat reads as 1.0
  /// and the surface is drawn fully settled with no special-casing.
  static double beat(
    double controllerValue,
    Duration start,
    Duration length, {
    Duration total = celebrationTotal,
  }) {
    if (length.inMicroseconds <= 0) return 1;
    final now = controllerValue * total.inMicroseconds;
    final t = (now - start.inMicroseconds) / length.inMicroseconds;
    return t.clamp(0.0, 1.0);
  }
}

/// Spacing scale. §10 forbids decorative flourish, so the scale is short.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Chrome only - the breathing room a full-bleed celebration or a home
  /// header needs, which the board scale never does.
  static const double xxl = 48;

  /// Minimum interactive target on the short axis at 375 width (§4.35).
  /// Input targets must be larger than the marks they make.
  static const double touchTarget = 44;
}

abstract final class Radii {
  /// §10: board and board-adjacent geometry stays at or below 8px. These two
  /// are unchanged and every existing call site keeps its current value.
  static const double small = 4;
  static const double medium = 8;
  static const BorderRadius smallAll = BorderRadius.all(Radius.circular(small));
  static const BorderRadius mediumAll =
      BorderRadius.all(Radius.circular(medium));

  // --- CHROME ONLY ---------------------------------------------------------
  // The owner relaxed §10's 8px cap for chrome - home, level select and the
  // completion surface. Anything named `chrome*` is forbidden on a play
  // surface: no board cell, no pad key, no grid element may use one.

  /// Home tiles, level-select cells, celebration stat blocks.
  static const double chromeMedium = 12;

  /// The card the finished board is handed back on, and full-width panels.
  static const double chromeLarge = 20;

  /// Small state pills only - a name pill overlapping the card edge, an ON
  /// badge. Never a button, never a tile, never a container. Pill-shaped
  /// everything is the house style of every generic Flutter template.
  static const double chromePill = 999;

  static const BorderRadius chromeMediumAll =
      BorderRadius.all(Radius.circular(chromeMedium));
  static const BorderRadius chromeLargeAll =
      BorderRadius.all(Radius.circular(chromeLarge));
  static const BorderRadius chromePillAll =
      BorderRadius.all(Radius.circular(chromePill));
}

/// Line weights (§4.33). Structure is drawn heavier than content, and three
/// distinct weights let a player learn the ruleset from the drawing without
/// being told. Where a board has only two kinds of boundary, use two of these
/// and say so in the report.
abstract final class Strokes {
  /// Cosmetic cell divider.
  static const double hairline = 1;

  /// Rule boundary - a 3x3 box, a run separator, a section edge.
  static const double rule = 2;

  /// Grid boundary - the outer edge of the whole board.
  static const double boundary = 3;

  /// Dash pattern for a secondary rule boundary, when two rules must be told
  /// apart at the same weight. Square-dotted, not rounded.
  static const double dashOn = 2;
  static const double dashOff = 3;
}

/// Shadow specs. CHROME ONLY (§5.1): exactly one shadow on the completion
/// card, and nothing else in the app casts. The colour always comes from
/// [PuzzleTokens.chromeShadow] so it themes; only the geometry lives here.
abstract final class Elevation {
  static const double cardBlur = 24;
  static const double cardOffsetY = 8;

  /// One soft drop shadow under the celebration card (§4.13).
  static List<BoxShadow> card(Color shadow) => <BoxShadow>[
        BoxShadow(
          color: shadow,
          blurRadius: cardBlur,
          offset: const Offset(0, cardOffsetY),
        ),
      ];

  static const double hardOffset = 4;

  /// Craft-house hard offset: zero blur, so the object reads as a physical
  /// cut-out rather than a floating Material card. Use for a lifted jigsaw
  /// piece or a pressed slab, never as general decoration.
  static List<BoxShadow> hard(Color shadow) => <BoxShadow>[
        BoxShadow(
          color: shadow,
          blurRadius: 0,
          offset: const Offset(hardOffset, hardOffset),
        ),
      ];
}

/// One type family throughout, self-hosted (§10). Every reference goes through
/// here, so the family is a one-line change.
///
/// This was `null` — the platform default — for the whole of the build so far,
/// which meant Roboto on Android, Segoe on Windows and San Francisco on iOS.
/// Beyond rendering differently on every platform, a neo-grotesque is precisely
/// what §4.40 is written against: the reference apps all carry a geometric
/// grotesque with large circular bowls, and Roboto's bowls measure 0.66
/// wide-over-tall against [family]'s 0.79-0.87.
///
/// §4.40's five letterform tests, all verified against the bundled files rather
/// than assumed:
///
/// * a `7` with **no crossbar** — as drawn.
/// * a `1` with an angled flag and **no foot serif** — as drawn.
/// * a **closed** `4` — the source face leaves it open; the bundled face
///   carries the stem to the cap line so the counter encloses.
/// * large, **near-circular** bowls on `6`/`8`/`9` — 0.788 / 0.802 / 0.788
///   wide-over-tall at Bold.
/// * a capital `I` with **full top and bottom crossbars** — added, so a lone
///   `I` in a Word Search or Cryptogram cell cannot read as a text cursor or a
///   grid line. Its ink is 2.27x a lowercase `l`'s.
///
/// Tabular figures are in the DEFAULT figures, not behind a `tnum` alternate,
/// so a module that forgets [tabular] still cannot make digits jitter. The
/// advance is 0.6763 em at Bold and 0.6992 em at Black — noticeably wider than
/// the neo-grotesque it replaces, which is why anything sizing type off a digit
/// advance reads [digitAdvanceEm] rather than carrying its own guess.
///
/// PuzzleSans is a modified Montserrat under the SIL OFL 1.1. Provenance,
/// the licence and the derivation recipe: `assets/fonts/NOTICE.md`,
/// `assets/fonts/OFL.txt`, `tool/fonts/build_puzzle_sans.py`.
abstract final class Type {
  static const String family = 'PuzzleSans';

  /// Cap height of a lining figure, in ems, for the bundled family. Digits are
  /// cap-height, so the ink a screenshot measures is this times the font size —
  /// never the font size itself. Anything solving a type size against a target
  /// ink height needs this rather than a rule of thumb.
  static const double capHeightEm = 0.70;

  /// Advance of a tabular figure, in ems, rounded up across the weights the
  /// chrome sets (Bold 0.6763, Black 0.6992). Over-reserving costs a point of
  /// glyph height; under-reserving clips a two-digit number.
  static const double digitAdvanceEm = 0.70;

  /// Required for grids and timers so digits do not jitter. Belt and braces
  /// now: the bundled family's default figures are already tabular, so this
  /// documents the intent and keeps the guarantee if the family ever changes.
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

  // --- chrome type (§4.1.3, §4.20) -----------------------------------------

  /// Home screen title. >= 34 logical px at 375 width, weight >= 700, and the
  /// largest thing on the screen. The type scale is pushed far past
  /// comfortable on purpose.
  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.05,
    letterSpacing: -0.5,
  );

  /// Celebration headline. One or two words. "Solved." / "Level Complete".
  /// No exclamation stack, no player name, no difficulty.
  static const TextStyle celebration = TextStyle(
    fontFamily: family,
    fontSize: 40,
    fontWeight: FontWeight.w800,
    height: 1.0,
    letterSpacing: -0.8,
  );

  /// Game tile / level-select header label, sitting on a field.
  static const TextStyle tileTitle = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.1,
  );

  /// Level numbers and tier tabs - tabular so digits do not jitter (§4.1.10).
  static const TextStyle tileNumber = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontFeatures: tabular,
  );

  /// A completion stat value: time, mistakes, stars. Local and factual only.
  static const TextStyle statValue = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
  );

  static const TextStyle statLabel = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.4,
  );

  // --- board glyph metrics (§4.34) -----------------------------------------

  /// Primary glyph height as a fraction of its cell - measured at 59% in one
  /// reference and 63% in the other, a cross-app constant. Multiply by the
  /// cell's side, not by a font size.
  static const double glyphOfCell = 0.60;

  /// Annotations - pencil marks, clue letters, provenance ghosts - as a
  /// fraction of the primary glyph.
  static const double annotationOfGlyph = 0.20;

  /// A pad key's glyph relative to the same glyph on the board: input targets
  /// are larger than the marks they make.
  static const double padGlyphOfCellGlyph = 1.54;
}
