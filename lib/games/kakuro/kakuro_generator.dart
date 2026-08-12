/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';
import 'kakuro_solver.dart';

class KakuroPuzzle extends PuzzleData {
  final int size;

  /// size*size. True where the cell is a wall / clue square.
  final List<bool> black;

  /// size*size. 0 on black cells, 1–9 on white ones.
  final List<int> solution;

  /// Sum of the across-run starting to the right of each black cell, or 0.
  final List<int> rightSum;

  /// Sum of the down-run starting below each black cell, or 0.
  final List<int> downSum;

  const KakuroPuzzle({
    required this.size,
    required this.black,
    required this.solution,
    required this.rightSum,
    required this.downSum,
  });

  List<int> get whiteCells => [
        for (var i = 0; i < black.length; i++)
          if (!black[i]) i,
      ];
}

class KakuroState {
  final int size;
  final List<bool> black;
  final List<int> solution;
  final List<int> rightSum;
  final List<int> downSum;

  /// Player entries, 0 where blank. Indexed like the grid.
  final List<int> values;

  /// Pencil marks per cell, as 9-bit masks.
  final List<int> pencil;

  int? selected;
  bool pencilMode;

  KakuroState({
    required this.size,
    required this.black,
    required this.solution,
    required this.rightSum,
    required this.downSum,
    required this.values,
    required this.pencil,
    this.selected,
    this.pencilMode = false,
  });

  factory KakuroState.fresh(KakuroPuzzle p) => KakuroState(
        size: p.size,
        black: p.black,
        solution: p.solution,
        rightSum: p.rightSum,
        downSum: p.downSum,
        values: List<int>.filled(p.size * p.size, 0),
        pencil: List<int>.filled(p.size * p.size, 0),
      );

  bool get isSolved {
    for (var i = 0; i < solution.length; i++) {
      if (black[i]) continue;
      if (values[i] != solution[i]) return false;
    }
    return true;
  }
  /// Is there anything in the selected cell to clear?
  bool get canEraseSelected {
    final cell = selected;
    if (cell == null || black[cell]) return false;
    return values[cell] != 0 || pencil[cell] != 0;
  }

  /// Clears the selected cell, digit and pencil marks alike. Returns whether
  /// anything changed.
  bool eraseSelected() {
    if (!canEraseSelected) return false;
    final cell = selected!;
    values[cell] = 0;
    pencil[cell] = 0;
    return true;
  }

}

/// Layout plus the derived runs. Built once and reused by generation,
/// validation and the board.
class KakuroLayout {
  final List<Run> runs;

  /// For each grid index, which runs it belongs to (across and down).
  final Map<int, List<int>> runsOfCell;

  const KakuroLayout(this.runs, this.runsOfCell);

  /// Solver arrays are indexed by position within [whiteCells], not by grid
  /// index, so the search stays dense.
  static ({
    List<Run> runs,
    List<List<int>> runsOfCell,
    List<int> whiteCells,
  }) forPuzzle(KakuroPuzzle p) {
    final whiteCells = p.whiteCells;
    final indexOf = <int, int>{
      for (var i = 0; i < whiteCells.length; i++) whiteCells[i]: i,
    };

    final runs = <Run>[];
    for (var i = 0; i < p.black.length; i++) {
      if (!p.black[i]) continue;
      final r = i ~/ p.size, c = i % p.size;

      if (p.rightSum[i] > 0) {
        final cells = <int>[];
        for (var cc = c + 1; cc < p.size; cc++) {
          final cell = r * p.size + cc;
          if (p.black[cell]) break;
          cells.add(indexOf[cell]!);
        }
        if (cells.length >= 2) runs.add(Run(cells, p.rightSum[i]));
      }
      if (p.downSum[i] > 0) {
        final cells = <int>[];
        for (var rr = r + 1; rr < p.size; rr++) {
          final cell = rr * p.size + c;
          if (p.black[cell]) break;
          cells.add(indexOf[cell]!);
        }
        if (cells.length >= 2) runs.add(Run(cells, p.downSum[i]));
      }
    }

    final runsOfCell = List.generate(whiteCells.length, (_) => <int>[]);
    for (var i = 0; i < runs.length; i++) {
      for (final cell in runs[i].cells) {
        runsOfCell[cell].add(i);
      }
    }

    return (runs: runs, runsOfCell: runsOfCell, whiteCells: whiteCells);
  }
}

class KakuroGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  /// 2 — the layout moved from a random scatter to a diagonal lattice, which
  /// changes every shipped grid.
  static const int version = 2;

  static const List<Tier> tierList = [
    Tier(id: 'easy', label: 'Easy', levelCount: 40),
    Tier(id: 'medium', label: 'Medium', levelCount: 40),
    Tier(id: 'hard', label: 'Hard', levelCount: 40),
  ];

  /// §4: tier is grid size plus run length.
  /// Runs of at most three stay: measured, longer ones almost never pin a grid
  /// down. `tool/sweep_kakuro.dart`, n=3000 per cell, found no uniquely
  /// solvable 9x9 at all with runs of four or five, against 1.4% with three.
  ///
  /// What changed is WHERE the walls go. A random scatter has to be pruned
  /// afterwards and the prune cascades, which left 13% of the grid playable —
  /// six white cells on an Easy 7x7, two disconnected scraps rather than a
  /// puzzle. The diagonal lattice gets runs of three in both directions by
  /// construction, so almost nothing is pruned: 43/49/54% playable across the
  /// three sizes, at the same uniqueness rate. Measured before and after.
  static const Map<TierId, ({int size, int maxRun, int attempts})> configs = {
    'easy': (size: 7, maxRun: 3, attempts: 400),
    // Uniqueness thins out fast as the grid grows — 8.7% of fills on a 7x7,
    // 1.4% on a 9x9, 0.2% on an 11x11 — so the bigger grids need proportionally
    // more tries before a seed is written off.
    'medium': (size: 9, maxRun: 3, attempts: 1200),
    'hard': (size: 11, maxRun: 3, attempts: 6000),
  };

  /// Grid size fixes the tier here, as it does for Nonogram, so the band is a
  /// consistency assertion. The real gate is "solvable by propagation alone",
  /// enforced in validate().
  static const Map<TierId, (int, int)> bands = {
    'easy': (0, 700),
    'medium': (701, 1100),
    'hard': (1101, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'easy': Duration(minutes: 4),
    'medium': Duration(minutes: 9),
    'hard': Duration(minutes: 16),
  };

  @override
  String get gameId => 'kakuro';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['easy']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['easy']!;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final config = configs[tier] ?? configs['easy']!;
    final prng = Prng.stream(seed, generatorVersion, tier);
    KakuroPuzzle? fallback;

    for (var attempt = 0; attempt < config.attempts; attempt++) {
      final black = latticeLayout(prng, config.size, config.maxRun);
      final puzzle = _fill(prng, config.size, black);
      if (puzzle == null) continue;

      final parts = KakuroLayout.forPuzzle(puzzle);
      if (parts.runs.isEmpty) continue;

      final rating = KakuroSolver.propagate(
        parts.whiteCells.length,
        parts.runs,
        parts.runsOfCell,
      );
      if (rating != null && rating.logical) return puzzle;
      fallback ??= puzzle;
    }

    // Nothing solvable by pure logic. validate() will reject this seed rather
    // than let a guess-required puzzle reach a player.
    return fallback ??
        KakuroPuzzle(
          size: config.size,
          black: List<bool>.filled(config.size * config.size, true),
          solution: List<int>.filled(config.size * config.size, 0),
          rightSum: List<int>.filled(config.size * config.size, 0),
          downSum: List<int>.filled(config.size * config.size, 0),
        );
  }

  /// Walls on the top row and left column, scattered walls inside, then any run
  /// of length 1 is walled off — a single-cell run is a giveaway, not a clue.
  /// One layout+fill attempt, exposed for `tool/sweep_kakuro.dart`. Not used
  /// at runtime.
  static KakuroPuzzle? debugAttempt(
    Prng prng,
    int size,
    int maxRun,
    double wallChance,
  ) =>
      _fill(prng, size, _layout(prng, size, maxRun, wallChance));

  static KakuroPuzzle? debugAttemptLattice(Prng prng, int size, int maxRun) =>
      _fill(prng, size, latticeLayout(prng, size, maxRun));

  static List<bool> debugLattice(Prng prng, int size, int maxRun) =>
      latticeLayout(prng, size, maxRun);

  /// Walls on a diagonal lattice instead of scattered at random.
  ///
  /// A random scatter has to be pruned afterwards — every white cell needs a
  /// run of at least two in BOTH directions — and that prune cascades: walling
  /// one cell orphans its neighbour, which orphans the next. Measured, it ate
  /// 87% of the board. A diagonal lattice with period maxRun+1 gives runs of
  /// exactly maxRun across AND down by construction, so there is almost
  /// nothing left to prune.
  static List<bool> latticeLayout(Prng prng, int size, int maxRun) {
    final period = maxRun + 1;
    final black = List<bool>.filled(size * size, false);
    for (var c = 0; c < size; c++) {
      black[c] = true;
    }
    for (var r = 0; r < size; r++) {
      black[r * size] = true;
    }

    final phase = prng.nextInt(period);
    // Which way the stripes lean, so a grid does not always look the same.
    final lean = prng.nextBool() ? 1 : period - 1;
    for (var r = 1; r < size; r++) {
      for (var c = 1; c < size; c++) {
        if ((r * lean + c + phase) % period == 0) black[r * size + c] = true;
      }
    }

    _pruneOrphans(black, size);
    return black;
  }

  /// Walls any white cell that lacks a run of two in either direction, to a
  /// fixpoint. Walling one cell can orphan its neighbour.
  static void _pruneOrphans(List<bool> black, int size) {
    var changed = true;
    var guard = 0;
    while (changed && guard++ < 60) {
      changed = false;
      for (var r = 1; r < size; r++) {
        for (var c = 1; c < size; c++) {
          final i = r * size + c;
          if (black[i]) continue;
          if (_runLength(black, size, r, c, 0, 1) < 2 ||
              _runLength(black, size, r, c, 1, 0) < 2) {
            black[i] = true;
            changed = true;
          }
        }
      }
    }
  }

  static List<bool> _layout(
    Prng prng,
    int size,
    int maxRun,
    double wallChance,
  ) {
    final black = List<bool>.filled(size * size, false);
    for (var c = 0; c < size; c++) {
      black[c] = true;
    }
    for (var r = 0; r < size; r++) {
      black[r * size] = true;
    }
    for (var r = 1; r < size; r++) {
      for (var c = 1; c < size; c++) {
        if (prng.nextDouble() < wallChance) black[r * size + c] = true;
      }
    }

    // Split any run longer than maxRun.
    for (var r = 1; r < size; r++) {
      var run = 0;
      for (var c = 1; c < size; c++) {
        if (black[r * size + c]) {
          run = 0;
          continue;
        }
        if (++run > maxRun) {
          black[r * size + c] = true;
          run = 0;
        }
      }
    }
    for (var c = 1; c < size; c++) {
      var run = 0;
      for (var r = 1; r < size; r++) {
        if (black[r * size + c]) {
          run = 0;
          continue;
        }
        if (++run > maxRun) {
          black[r * size + c] = true;
          run = 0;
        }
      }
    }

    // Every white cell must sit in an across-run AND a down-run of at least two
    // cells. A cell alone in one direction carries no constraint that way, and
    // dropping such runs is what made the first version of this generator emit
    // puzzles with multiple solutions every single time. Iterate to a fixpoint,
    // because walling one cell can orphan its neighbour.
    var changed = true;
    var guard = 0;
    while (changed && guard++ < 60) {
      changed = false;
      for (var r = 1; r < size; r++) {
        for (var c = 1; c < size; c++) {
          final i = r * size + c;
          if (black[i]) continue;
          if (_runLength(black, size, r, c, 0, 1) < 2 ||
              _runLength(black, size, r, c, 1, 0) < 2) {
            black[i] = true;
            changed = true;
          }
        }
      }
    }
    return black;
  }

  static int _runLength(
    List<bool> black,
    int size,
    int r,
    int c,
    int dr,
    int dc,
  ) {
    var length = 1;
    for (var i = 1;; i++) {
      final rr = r + dr * i, cc = c + dc * i;
      if (rr >= size || cc >= size || black[rr * size + cc]) break;
      length++;
    }
    for (var i = 1;; i++) {
      final rr = r - dr * i, cc = c - dc * i;
      if (rr < 1 || cc < 1 || black[rr * size + cc]) break;
      length++;
    }
    return length;
  }

  /// Backtracks digits into the white cells, respecting "no repeat within a
  /// run", then reads the sums back off the finished grid.
  ///
  /// The digit order is deliberately biased low or high per row and per column
  /// rather than uniformly random. A run's sum is what makes it constraining:
  /// 3-in-two-cells is only {1,2}, but 10-in-two-cells is any of four pairs. A
  /// uniformly random fill produces middling sums almost everywhere, and
  /// measured, that gave puzzles with five or more solutions 59 times out of
  /// 60. Pushing sums toward their extremes is what makes a Kakuro pin down.
  static KakuroPuzzle? _fill(Prng prng, int size, List<bool> black) {
    final values = List<int>.filled(size * size, 0);
    final white = [
      for (var i = 0; i < black.length; i++)
        if (!black[i]) i,
    ];
    if (white.length < 4) return null;

    final rowPrefersLow = [for (var r = 0; r < size; r++) prng.nextBool()];
    final colPrefersLow = [for (var c = 0; c < size; c++) prng.nextBool()];

    bool conflicts(int cell, int digit) {
      final r = cell ~/ size, c = cell % size;
      for (var cc = c - 1; cc >= 1 && !black[r * size + cc]; cc--) {
        if (values[r * size + cc] == digit) return true;
      }
      for (var cc = c + 1; cc < size && !black[r * size + cc]; cc++) {
        if (values[r * size + cc] == digit) return true;
      }
      for (var rr = r - 1; rr >= 1 && !black[rr * size + c]; rr--) {
        if (values[rr * size + c] == digit) return true;
      }
      for (var rr = r + 1; rr < size && !black[rr * size + c]; rr++) {
        if (values[rr * size + c] == digit) return true;
      }
      return false;
    }

    var steps = 0;
    bool place(int index) {
      if (index == white.length) return true;
      if (steps++ > 200000) return false;
      final cell = white[index];
      final r = cell ~/ size, c = cell % size;
      final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9];
      prng.shuffle(digits);
      // Both directions vote; when they agree the pull toward an extreme sum is
      // strong, and when they disagree the shuffle decides.
      final votes = (rowPrefersLow[r] ? 1 : -1) + (colPrefersLow[c] ? 1 : -1);
      if (votes > 0) {
        digits.sort();
      } else if (votes < 0) {
        digits.sort((a, b) => b.compareTo(a));
      }
      for (final d in digits) {
        if (conflicts(cell, d)) continue;
        values[cell] = d;
        if (place(index + 1)) return true;
        values[cell] = 0;
      }
      return false;
    }

    if (!place(0)) return null;

    final rightSum = List<int>.filled(size * size, 0);
    final downSum = List<int>.filled(size * size, 0);
    for (var i = 0; i < black.length; i++) {
      if (!black[i]) continue;
      final r = i ~/ size, c = i % size;

      var sum = 0, count = 0;
      for (var cc = c + 1; cc < size && !black[r * size + cc]; cc++) {
        sum += values[r * size + cc];
        count++;
      }
      if (count >= 2) rightSum[i] = sum;

      sum = 0;
      count = 0;
      for (var rr = r + 1; rr < size && !black[rr * size + c]; rr++) {
        sum += values[rr * size + c];
        count++;
      }
      if (count >= 2) downSum[i] = sum;
    }

    return KakuroPuzzle(
      size: size,
      black: black,
      solution: values,
      rightSum: rightSum,
      downSum: downSum,
    );
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as KakuroPuzzle;
    final parts = KakuroLayout.forPuzzle(p);

    if (parts.runs.isEmpty || parts.whiteCells.length < 6) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'degenerate layout',
      );
    }

    // Every white cell must be constrained by at least one run, or it is a free
    // choice and the puzzle has many solutions.
    for (final runs in parts.runsOfCell) {
      if (runs.isEmpty) {
        return const ValidationResult(
          uniqueSolution: false,
          difficultyScore: -1,
          hardestTechnique: 'unconstrained cell',
        );
      }
    }

    // Propagation only ever makes forced deductions, so a grid it completes on
    // its own is necessarily the single solution — proving uniqueness and
    // no-guessing-required in one pass. That matters practically as well as
    // logically: the exhaustive counter takes seventeen seconds on an 11x11,
    // and would make the manifest build unusable.
    final deduced = List<int>.filled(parts.whiteCells.length, 0);
    final rating = KakuroSolver.propagate(
      parts.whiteCells.length,
      parts.runs,
      parts.runsOfCell,
      into: deduced,
    );
    if (rating == null || !rating.logical) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'needs guessing',
      );
    }

    // And it must have landed on the grid the generator intended, which catches
    // any bug in the sum derivation immediately.
    for (var i = 0; i < parts.whiteCells.length; i++) {
      if (deduced[i] != p.solution[parts.whiteCells[i]]) {
        return const ValidationResult(
          uniqueSolution: false,
          difficultyScore: -1,
          hardestTechnique: 'solver disagreed with the intended grid',
        );
      }
    }

    return ValidationResult(
      uniqueSolution: true,
      // Size-dominated so the tiers separate; the propagation pass count orders
      // puzzles within a tier.
      difficultyScore: p.size * p.size * 10 + rating.passes,
      hardestTechnique: '${rating.passes} passes',
    );
  }
}
