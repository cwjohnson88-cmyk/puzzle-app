/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';
import 'sudoku_solver.dart';

class SudokuPuzzle extends PuzzleData {
  /// 81 cells, row-major. 0 means empty.
  final List<int> givens;

  /// The one valid completion. Carried with the puzzle so the board can score
  /// mistakes without re-solving on every keystroke.
  final List<int> solution;

  const SudokuPuzzle({required this.givens, required this.solution});

  int get clueCount => givens.where((v) => v != 0).length;
}

/// Live board state. [values] starts as a copy of the givens.
class SudokuState {
  final List<int> givens;
  final List<int> solution;
  final List<int> values;

  /// Pencil marks per cell, as 9-bit candidate masks.
  final List<int> pencil;

  int? selected;
  bool pencilMode;

  /// Move history for undo, newest last.
  ///
  /// Deliberately not serialized: it would grow the autosaved row on every
  /// keystroke for a feature that only matters while the board is on screen.
  /// Reopening a puzzle starts with an empty history.
  final List<SudokuMove> history = [];

  SudokuState({
    required this.givens,
    required this.solution,
    required this.values,
    required this.pencil,
    this.selected,
    this.pencilMode = false,
  });

  factory SudokuState.fresh(SudokuPuzzle puzzle) => SudokuState(
        givens: List<int>.from(puzzle.givens),
        solution: List<int>.from(puzzle.solution),
        values: List<int>.from(puzzle.givens),
        pencil: List<int>.filled(81, 0),
      );

  bool isGiven(int i) => givens[i] != 0;

  /// Records the state of [cell] so it can be restored. Call before mutating.
  void remember(int cell) => rememberGroup([cell]);

  /// Snapshots several cells as ONE undoable move.
  ///
  /// Entering a digit with "Auto-remove candidates" on does not touch one cell,
  /// it strips that digit from the pencil marks of up to twenty peers as well —
  /// and a hint does the same. Recording only the entered cell meant Undo put
  /// the digit back but left the peer pencil marks destroyed, quietly throwing
  /// away work the player had done. One move now carries every cell it changed,
  /// and [undo] restores all of them together.
  void rememberGroup(Iterable<int> cells) {
    final snapshot = <int, ({int value, int pencil})>{};
    for (final cell in cells) {
      snapshot.putIfAbsent(
        cell,
        () => (value: values[cell], pencil: pencil[cell]),
      );
    }
    if (snapshot.isEmpty) return;
    history.add(SudokuMove(snapshot));
    // A long game is thousands of entries; there is no reason to keep them all.
    if (history.length > 200) history.removeAt(0);
  }

  bool get canUndo => history.isNotEmpty;

  /// Reverts the last change and returns the cell it touched, or null.
  ///
  /// Undo does NOT give back a mistake. It restores the board, not the record:
  /// if a wrong digit could be undone away, a player could try all nine and
  /// keep a clean sheet, and the star thresholds in §5 would mean nothing.
  int? undo() {
    if (history.isEmpty) return null;
    final move = history.removeLast();
    for (final entry in move.cells.entries) {
      values[entry.key] = entry.value.value;
      pencil[entry.key] = entry.value.pencil;
    }
    selected = move.primary;
    return move.primary;
  }

  /// Is there anything in the selected cell to get rid of?
  bool get canEraseSelected {
    final cell = selected;
    if (cell == null || isGiven(cell)) return false;
    return values[cell] != 0 || pencil[cell] != 0;
  }

  /// Clears the selected cell, digit and pencil marks alike. Returns whether
  /// anything actually changed, so callers know if a repaint is owed.
  ///
  /// Undoable: a wrong digit still costs a mistake, and erasing it does not
  /// buy that back — but leaving one on the board corrupts every deduction the
  /// player makes afterwards, so removing it has to be effortless.
  bool eraseSelected() {
    if (!canEraseSelected) return false;
    final cell = selected!;
    remember(cell);
    values[cell] = 0;
    pencil[cell] = 0;
    return true;
  }

  bool get isSolved {
    for (var i = 0; i < 81; i++) {
      if (values[i] != solution[i]) return false;
    }
    return true;
  }

  /// Cells whose entry breaks a row, column or box. Only used for display when
  /// the player turns "highlight duplicates" on.
  Set<int> conflicts() {
    final bad = <int>{};
    for (final unit in units) {
      final seen = <int, List<int>>{};
      for (final i in unit) {
        final v = values[i];
        if (v == 0) continue;
        (seen[v] ??= []).add(i);
      }
      for (final group in seen.values) {
        if (group.length > 1) bad.addAll(group);
      }
    }
    return bad;
  }
}

/// One reversible change to a cell.
/// One undoable move: the prior value and pencil mask of every cell it changed.
///
/// The first cell entered is the [primary] one — the caret returns there on
/// undo, and it is what [remember] records for a single-cell change.
class SudokuMove {
  final Map<int, ({int value, int pencil})> cells;

  const SudokuMove(this.cells);

  int get primary => cells.keys.first;
}

class SudokuGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  static const int version = 1;

  static const List<Tier> tierList = [
    Tier(id: 'easy', label: 'Easy', levelCount: 60),
    Tier(id: 'medium', label: 'Medium', levelCount: 60),
    Tier(id: 'hard', label: 'Hard', levelCount: 60),
    Tier(id: 'expert', label: 'Expert', levelCount: 60),
  ];

  /// Measured difficulty bands. A puzzle is filed by what the solver actually
  /// had to do to it, not by the settings that produced it — §13's whole point.
  ///
  /// Calibrated from the observed distribution (tool/calibrate_sudoku.dart),
  /// not guessed: the digging configurations below produce median scores of
  /// roughly 42 / 62 / 98 / 144, and each band is set so a tier's own
  /// configuration fills it comfortably. Re-run the calibrator and revisit
  /// these if the generator changes.
  static const Map<TierId, (int, int)> bands = {
    'easy': (0, 47),
    'medium': (48, 79),
    'hard': (80, 124),
    'expert': (125, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'easy': Duration(minutes: 6),
    'medium': Duration(minutes: 12),
    'hard': Duration(minutes: 20),
    'expert': Duration(minutes: 32),
  };

  /// How hard to dig for each tier.
  ///
  /// Clue count alone barely moves difficulty — measured, a 24-clue grid is
  /// usually still a hidden-singles exercise. So the harder tiers dig several
  /// times from the same seed and keep the puzzle the solver found hardest.
  /// Still fully deterministic: the attempts come off one seeded stream, so the
  /// chosen grid is identical everywhere.
  static const Map<TierId, ({int targetClues, bool symmetric, int attempts})>
      _digging = {
    'easy': (targetClues: 40, symmetric: true, attempts: 1),
    'medium': (targetClues: 33, symmetric: true, attempts: 3),
    'hard': (targetClues: 27, symmetric: true, attempts: 8),
    'expert': (targetClues: 22, symmetric: false, attempts: 14),
  };

  @override
  String get gameId => 'sudoku';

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
    final prng = Prng.stream(seed, generatorVersion, tier);
    final solution = SudokuSolver.fullGrid(prng);
    final config = _digging[tier] ?? _digging['easy']!;

    List<int>? best;
    // Below any real score, INCLUDING the -1 an unsolvable dig earns. Starting
    // at -1 made the documented fallback dead code: `score > bestScore` is
    // `-1 > -1` == false, so a run in which every attempt was unsolvable left
    // `best` null and the `best!` below threw instead of keeping one. No
    // shipped seed hits that (they are verified at build), but the fallback
    // the comment promises has to actually exist.
    var bestScore = -2;
    for (var attempt = 0; attempt < config.attempts; attempt++) {
      final givens = _dig(prng, solution, config);
      final rating = SudokuSolver.rate(givens);
      // Puzzles needing a guess score -1 and lose to any logical puzzle, so a
      // tier only falls back to one if every attempt was unsolvable.
      final score = rating?.score ?? -1;
      if (score > bestScore) {
        bestScore = score;
        best = givens;
      }
    }

    return SudokuPuzzle(givens: best!, solution: solution);
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as SudokuPuzzle;
    final solutions = SudokuSolver.countSolutions(p.givens);
    final rating = SudokuSolver.rate(p.givens);

    return ValidationResult(
      uniqueSolution: solutions == 1,
      // A puzzle that cannot be finished by logic scores -1, which falls
      // outside every band, so the manifest builder discards it. Unique but
      // only solvable by trial and error is not good enough to ship.
      difficultyScore: rating?.score ?? -1,
      hardestTechnique: rating?.hardest.label ?? 'guessing',
    );
  }

  /// Removes clues in a seeded order, keeping the solution unique at every
  /// step. Symmetric digging removes a cell and its 180° partner together,
  /// which is what makes a grid look like a real Sudoku.
  List<int> _dig(
    Prng prng,
    List<int> solution,
    ({int targetClues, bool symmetric, int attempts}) config,
  ) {
    final grid = List<int>.from(solution);
    var clues = 81;

    final order = List<int>.generate(81, (i) => i);
    prng.shuffle(order);

    for (final i in order) {
      if (clues <= config.targetClues) break;
      if (grid[i] == 0) continue;

      final partner = config.symmetric ? 80 - i : i;
      if (grid[partner] == 0 && partner != i) continue;

      final savedI = grid[i];
      final savedPartner = grid[partner];
      grid[i] = 0;
      grid[partner] = 0;

      if (SudokuSolver.countSolutions(grid) == 1) {
        clues -= (partner == i) ? 1 : 2;
      } else {
        grid[i] = savedI;
        grid[partner] = savedPartner;
      }
    }
    return grid;
  }
}
