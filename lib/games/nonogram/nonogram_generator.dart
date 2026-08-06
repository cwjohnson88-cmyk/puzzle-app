/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';
import 'nonogram_solver.dart';

class NonogramPuzzle extends PuzzleData {
  final int size;
  final List<bool> solution;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;

  const NonogramPuzzle({
    required this.size,
    required this.solution,
    required this.rowClues,
    required this.colClues,
  });
}

class NonogramState {
  final int size;
  final List<bool> solution;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;

  /// What the player has marked. [Cell.empty] is a deliberate cross, not an
  /// untouched cell — players rely on crosses to reason.
  final List<Cell> marks;

  /// Cross mode instead of fill mode.
  bool crossing;

  NonogramState({
    required this.size,
    required this.solution,
    required this.rowClues,
    required this.colClues,
    required this.marks,
    this.crossing = false,
  });

  factory NonogramState.fresh(NonogramPuzzle p) => NonogramState(
        size: p.size,
        solution: p.solution,
        rowClues: p.rowClues,
        colClues: p.colClues,
        marks: List<Cell>.filled(p.size * p.size, Cell.unknown),
      );

  /// Crosses are bookkeeping; only the filled cells decide the puzzle.
  bool get isSolved {
    for (var i = 0; i < solution.length; i++) {
      if (solution[i] && marks[i] != Cell.filled) return false;
      if (!solution[i] && marks[i] == Cell.filled) return false;
    }
    return true;
  }

  bool isRowComplete(int r) {
    for (var c = 0; c < size; c++) {
      final i = r * size + c;
      if (solution[i] != (marks[i] == Cell.filled)) return false;
    }
    return true;
  }

  bool isColComplete(int c) {
    for (var r = 0; r < size; r++) {
      final i = r * size + c;
      if (solution[i] != (marks[i] == Cell.filled)) return false;
    }
    return true;
  }
}

class NonogramGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  static const int version = 1;

  /// §4: tier is grid size.
  static const List<Tier> tierList = [
    Tier(id: 'size5', label: '5×5', levelCount: 40),
    Tier(id: 'size10', label: '10×10', levelCount: 40),
    Tier(id: 'size15', label: '15×15', levelCount: 40),
    Tier(id: 'size20', label: '20×20', levelCount: 40),
  ];

  static const Map<TierId, ({int size, double density})> configs = {
    'size5': (size: 5, density: 0.55),
    'size10': (size: 10, density: 0.55),
    'size15': (size: 15, density: 0.52),
    'size20': (size: 20, density: 0.50),
  };

  /// For Nonogram the tier IS the grid size (§4), so unlike Sudoku there is no
  /// independent difficulty to bin by — a 10x10 cannot turn out to belong in
  /// the 15x15 tier. The band check is therefore a consistency assertion, not a
  /// measurement: it catches a puzzle generated at the wrong size. The real
  /// gate for this game is line-solvability, enforced in validate().
  ///
  /// The score is area-dominated so the bands separate cleanly, with the sweep
  /// count riding along in the low digits to order puzzles within a tier.
  static const Map<TierId, (int, int)> bands = {
    'size5': (0, 500),
    'size10': (501, 1500),
    'size15': (1501, 3000),
    'size20': (3001, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'size5': Duration(minutes: 1),
    'size10': Duration(minutes: 5),
    'size15': Duration(minutes: 12),
    'size20': Duration(minutes: 22),
  };

  /// How many random grids to try before giving up on a seed. Most are
  /// line-solvable; a few are not, and those are rejected rather than shipped.
  static const int attemptsPerSeed = 12;

  @override
  String get gameId => 'nonogram';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['size5']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['size5']!;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final config = configs[tier] ?? configs['size5']!;
    final prng = Prng.stream(seed, generatorVersion, tier);
    final size = config.size;

    NonogramPuzzle? fallback;

    for (var attempt = 0; attempt < attemptsPerSeed; attempt++) {
      final solution = [
        for (var i = 0; i < size * size; i++)
          prng.nextDouble() < config.density,
      ];

      // A blank row or column reads as a "0" clue, which is legal but makes a
      // dull puzzle and a confusing one at 5x5. Reroll rather than ship it.
      if (_hasEmptyLine(solution, size)) continue;

      final puzzle = _puzzleFrom(solution, size);
      final outcome = NonogramSolver.solve(
        width: size,
        height: size,
        rowClues: puzzle.rowClues,
        colClues: puzzle.colClues,
      );
      if (outcome.solved) return puzzle;
      fallback ??= puzzle;
    }

    // Nothing line-solvable after every attempt. Hand back the first one and
    // let validate() reject the seed — the manifest must never ship a puzzle
    // that cannot be finished by logic.
    return fallback ?? _puzzleFrom(List<bool>.filled(size * size, true), size);
  }

  static bool _hasEmptyLine(List<bool> solution, int size) {
    for (var r = 0; r < size; r++) {
      var any = false;
      for (var c = 0; c < size; c++) {
        if (solution[r * size + c]) {
          any = true;
          break;
        }
      }
      if (!any) return true;
    }
    for (var c = 0; c < size; c++) {
      var any = false;
      for (var r = 0; r < size; r++) {
        if (solution[r * size + c]) {
          any = true;
          break;
        }
      }
      if (!any) return true;
    }
    return false;
  }

  static NonogramPuzzle _puzzleFrom(List<bool> solution, int size) {
    final rowClues = [
      for (var r = 0; r < size; r++)
        NonogramSolver.clueFor([
          for (var c = 0; c < size; c++) solution[r * size + c],
        ]),
    ];
    final colClues = [
      for (var c = 0; c < size; c++)
        NonogramSolver.clueFor([
          for (var r = 0; r < size; r++) solution[r * size + c],
        ]),
    ];
    return NonogramPuzzle(
      size: size,
      solution: solution,
      rowClues: rowClues,
      colClues: colClues,
    );
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as NonogramPuzzle;
    final outcome = NonogramSolver.solve(
      width: p.size,
      height: p.size,
      rowClues: p.rowClues,
      colClues: p.colClues,
    );

    if (!outcome.solved) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'needs guessing',
      );
    }

    // Line logic reaching a complete grid proves the solution is unique: every
    // cell it filled was forced. Confirm it landed on the intended grid too,
    // which catches any clue-generation bug immediately.
    for (var i = 0; i < p.solution.length; i++) {
      final expected = p.solution[i] ? Cell.filled : Cell.empty;
      if (outcome.cells[i] != expected) {
        return const ValidationResult(
          uniqueSolution: false,
          difficultyScore: -1,
          hardestTechnique: 'solver disagreed with the intended grid',
        );
      }
    }

    return ValidationResult(
      uniqueSolution: true,
      // Area dominates so tiers separate unambiguously; the sweep count rides
      // in the low digits to order puzzles inside a tier.
      difficultyScore: p.size * p.size * 10 + outcome.passes,
      hardestTechnique: '${outcome.passes} sweeps',
    );
  }
}
