/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';
import 'minesweeper_solver.dart';

class MinesweeperPuzzle extends PuzzleData {
  final int width;
  final int height;
  final List<bool> mines;

  /// The cell the board opens on. Always in a zero region (§13).
  final int opening;

  const MinesweeperPuzzle({
    required this.width,
    required this.height,
    required this.mines,
    required this.opening,
  });

  int get mineCount => mines.where((m) => m).length;

  Board get board => Board(width: width, height: height, mines: mines);
}

class MinesweeperState {
  final int width;
  final int height;
  final List<bool> mines;
  final int opening;
  final List<Known> known;

  /// Cells the player has flagged. Separate from [known], which is the solver's
  /// vocabulary — a player's flag can be wrong.
  final Set<int> flags;

  /// Mines the player walked into. Kept visible so the board reads honestly.
  final Set<int> detonated;

  bool flagMode;

  /// Set when a mine goes off. One is enough: the game is over and the only
  /// way on is to start the level again.
  bool lost;

  MinesweeperState({
    required this.width,
    required this.height,
    required this.mines,
    required this.opening,
    required this.known,
    required this.flags,
    required this.detonated,
    this.flagMode = false,
    this.lost = false,
  });

  factory MinesweeperState.fresh(MinesweeperPuzzle p) {
    final known = List<Known>.filled(p.width * p.height, Known.hidden);
    final state = MinesweeperState(
      width: p.width,
      height: p.height,
      mines: p.mines,
      opening: p.opening,
      known: known,
      flags: <int>{},
      detonated: <int>{},
    );
    // Deliberately NOT opened. The board starts the way Minesweeper has always
    // started — every square closed. The guaranteed opening still exists and
    // is still what the no-guess proof rests on; it is just spent on the
    // player's first tap instead of before they arrive. See `beginAt`.
    return state;
  }

  /// Has the player broken ground yet?
  bool get started => known.contains(Known.revealed);

  /// The first tap. Opens the guaranteed region, plus wherever the player
  /// actually tapped if that is safe, and never detonates.
  ///
  /// Classic Minesweeper never kills you on move one, and this puzzle's
  /// solvability was verified from [opening] specifically — so the first tap
  /// spends that opening whatever the player aimed at, and their own cell opens
  /// too when it is not a mine.
  void beginAt(int cell) {
    MinesweeperSolver.reveal(board, opening, known);
    if (!mines[cell]) MinesweeperSolver.reveal(board, cell, known);
  }

  Board get board => Board(width: width, height: height, mines: mines);

  int get mineCount => mines.where((m) => m).length;

  int get flagsRemaining => mineCount - flags.length;



  bool get isSolved {
    for (var i = 0; i < mines.length; i++) {
      if (!mines[i] && known[i] != Known.revealed) return false;
    }
    return true;
  }
}

class MinesweeperGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  static const int version = 1;

  /// §4: classic densities.
  static const List<Tier> tierList = [
    Tier(id: 'beginner', label: 'Beginner', levelCount: 40),
    Tier(id: 'intermediate', label: 'Intermediate', levelCount: 40),
    Tier(id: 'expert', label: 'Expert', levelCount: 40),
  ];

  static const Map<TierId, ({int width, int height, int mines})> configs = {
    'beginner': (width: 9, height: 9, mines: 10),
    'intermediate': (width: 16, height: 16, mines: 40),
    'expert': (width: 30, height: 16, mines: 99),
  };

  /// Board area fixes the tier, so the band is a consistency assertion. The
  /// real gate is no-guess solvability, enforced in validate().
  /// Measured: 81-94 / 256-294 / 480-511 for the three board sizes.
  static const Map<TierId, (int, int)> bands = {
    'beginner': (0, 150),
    'intermediate': (151, 400),
    'expert': (401, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'beginner': Duration(seconds: 90),
    'intermediate': Duration(minutes: 6),
    'expert': Duration(minutes: 14),
  };

  /// Mine layouts to try per seed. No-guess boards are a minority of random
  /// layouts, so this needs to be generous.
  static const int attemptsPerSeed = 900;

  @override
  String get gameId => 'minesweeper';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['beginner']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['beginner']!;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final config = configs[tier] ?? configs['beginner']!;
    final prng = Prng.stream(seed, generatorVersion, tier);
    final cells = config.width * config.height;

    MinesweeperPuzzle? fallback;

    for (var attempt = 0; attempt < attemptsPerSeed; attempt++) {
      // Pick the opening first and keep its 3x3 clear, which guarantees it
      // starts a zero region — §13's "first click always opens a zero region".
      final opening = prng.nextInt(cells);
      final board = Board(
        width: config.width,
        height: config.height,
        mines: List<bool>.filled(cells, false),
      );
      final forbidden = {opening, ...board.neighbours(opening)};

      final candidates = [
        for (var i = 0; i < cells; i++)
          if (!forbidden.contains(i)) i,
      ];
      if (candidates.length < config.mines) continue;
      prng.shuffle(candidates);

      final mines = List<bool>.filled(cells, false);
      for (var i = 0; i < config.mines; i++) {
        mines[candidates[i]] = true;
      }

      final puzzle = MinesweeperPuzzle(
        width: config.width,
        height: config.height,
        mines: mines,
        opening: opening,
      );

      final result = MinesweeperSolver.solve(puzzle.board, opening);
      if (result.solved) return puzzle;
      fallback ??= puzzle;
    }

    // No no-guess layout found for this seed. validate() rejects it rather than
    // ship a board with a coin flip in it.
    return fallback ??
        MinesweeperPuzzle(
          width: config.width,
          height: config.height,
          mines: List<bool>.filled(cells, false),
          opening: 0,
        );
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as MinesweeperPuzzle;
    final board = p.board;

    if (p.mineCount == 0) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'no mines placed',
      );
    }

    // The opening must genuinely be a zero region, or the player's first move
    // is a stare at a single number.
    if (board.mines[p.opening] || board.adjacentMines(p.opening) != 0) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'opening is not a zero region',
      );
    }

    final result = MinesweeperSolver.solve(board, p.opening);
    if (!result.solved) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'needs guessing',
      );
    }

    return ValidationResult(
      uniqueSolution: true,
      // Area-dominated so tiers separate; the subset-rule count rides along to
      // order boards within a tier by how much real reasoning they need.
      difficultyScore: p.width * p.height + result.subsetDeductions,
      hardestTechnique: result.subsetDeductions > 0
          ? 'subset rule x${result.subsetDeductions}'
          : 'counting only',
    );
  }
}
