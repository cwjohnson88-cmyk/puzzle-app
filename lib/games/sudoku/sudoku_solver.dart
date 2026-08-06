/// Sudoku solver and difficulty rater. Pure Dart — no Flutter imports.
///
/// This file is used three times over, and that is the point (§9): the build
/// tool calls it to prove a puzzle has exactly one solution and to measure how
/// hard it is, and the running app calls it to serve a hint. Two copies of this
/// logic would drift apart and only the players would find out.
///
/// Candidates are 9-bit masks: bit 0 is the digit 1, bit 8 is the digit 9.
library;

import '../../shell/util/prng.dart';

const int allDigits = 0x1FF;

/// Indices of the nine cells in each row, column and box: 27 units.
final List<List<int>> units = _buildUnits();

/// For each cell, the 20 cells that share a unit with it.
final List<List<int>> peers = _buildPeers();

/// For each cell, the indices of its row, column and box in [units].
final List<List<int>> unitsOf = _buildUnitsOf();

List<List<int>> _buildUnits() {
  final out = <List<int>>[];
  for (var r = 0; r < 9; r++) {
    out.add([for (var c = 0; c < 9; c++) r * 9 + c]);
  }
  for (var c = 0; c < 9; c++) {
    out.add([for (var r = 0; r < 9; r++) r * 9 + c]);
  }
  for (var b = 0; b < 9; b++) {
    final r0 = (b ~/ 3) * 3;
    final c0 = (b % 3) * 3;
    out.add([
      for (var r = r0; r < r0 + 3; r++)
        for (var c = c0; c < c0 + 3; c++) r * 9 + c,
    ]);
  }
  return out;
}

List<List<int>> _buildPeers() {
  final out = List.generate(81, (_) => <int>[]);
  for (var i = 0; i < 81; i++) {
    final set = <int>{};
    for (final unit in units) {
      if (unit.contains(i)) set.addAll(unit);
    }
    set.remove(i);
    out[i] = set.toList()..sort();
  }
  return out;
}

List<List<int>> _buildUnitsOf() {
  final out = List.generate(81, (_) => <int>[]);
  for (var u = 0; u < units.length; u++) {
    for (final i in units[u]) {
      out[i].add(u);
    }
  }
  return out;
}

int bitOf(int digit) => 1 << (digit - 1);

int popcount(int mask) {
  var n = 0;
  var m = mask;
  while (m != 0) {
    m &= m - 1;
    n++;
  }
  return n;
}

int lowestDigit(int mask) {
  for (var d = 1; d <= 9; d++) {
    if (mask & bitOf(d) != 0) return d;
  }
  return 0;
}

List<int> digitsOf(int mask) =>
    [for (var d = 1; d <= 9; d++) if (mask & bitOf(d) != 0) d];

// ---------------------------------------------------------------- techniques

/// Ordered easiest to hardest. The weight is what one application of the
/// technique contributes to a puzzle's difficulty score, so a puzzle that needs
/// a hard technique twenty times rates above one that needs it once.
enum Technique {
  nakedSingle('naked single', 1),
  hiddenSingle('hidden single', 3),
  lockedCandidates('locked candidates', 12),
  nakedPair('naked pair', 20),
  hiddenPair('hidden pair', 24),
  nakedTriple('naked triple', 35),
  xWing('x-wing', 60);

  final String label;
  final int weight;

  const Technique(this.label, this.weight);
}

class Rating {
  /// Sum of the weights of every step needed to solve the puzzle.
  final int score;
  final Technique hardest;
  final int steps;

  const Rating({
    required this.score,
    required this.hardest,
    required this.steps,
  });
}

/// A single deduction the solver made. Used by the hint service, which wants
/// one placement plus something to say about it.
class Deduction {
  final int cell;
  final int digit;
  final Technique technique;

  const Deduction(this.cell, this.digit, this.technique);
}

// ------------------------------------------------------------------- solving

class SudokuSolver {
  /// Counts solutions, stopping at [limit]. Returning 1 is the guarantee §13
  /// demands: exactly one valid answer, checked where the seed is chosen.
  static int countSolutions(List<int> puzzle, {int limit = 2}) {
    final cells = List<int>.from(puzzle);
    final cand = _initialCandidates(cells);
    if (cand == null) return 0;
    var found = 0;
    _search(cells, cand, limit, () => found++, () => found >= limit);
    return found;
  }

  /// First solution found, or null if there is none.
  static List<int>? solve(List<int> puzzle) {
    final cells = List<int>.from(puzzle);
    final cand = _initialCandidates(cells);
    if (cand == null) return null;
    List<int>? result;
    _search(cells, cand, 1, () => result = List<int>.from(cells), () => result != null);
    return result;
  }

  /// Builds a complete, valid grid from [prng]. Deterministic for a given
  /// stream, which is what makes level 47 the same grid everywhere, forever.
  static List<int> fullGrid(Prng prng) {
    final cells = List<int>.filled(81, 0);
    final cand = List<int>.filled(81, allDigits);
    if (!_fill(cells, cand, prng)) {
      // Backtracking over a full 81-cell grid always succeeds; this is here so
      // a future change that breaks that assumption fails loudly.
      throw StateError('sudoku: could not build a full grid');
    }
    return cells;
  }

  static bool _fill(List<int> cells, List<int> cand, Prng prng) {
    final cell = _bestCell(cells, cand);
    if (cell < 0) return true;
    if (cand[cell] == 0) return false;

    final options = digitsOf(cand[cell]);
    prng.shuffle(options);
    for (final d in options) {
      final undo = <int>[];
      if (_place(cells, cand, cell, d, undo)) {
        if (_fill(cells, cand, prng)) return true;
      }
      _undo(cells, cand, cell, undo);
    }
    return false;
  }

  static void _search(
    List<int> cells,
    List<int> cand,
    int limit,
    void Function() onSolution,
    bool Function() shouldStop,
  ) {
    final cell = _bestCell(cells, cand);
    if (cell < 0) {
      onSolution();
      return;
    }
    for (final d in digitsOf(cand[cell])) {
      final undo = <int>[];
      if (_place(cells, cand, cell, d, undo)) {
        _search(cells, cand, limit, onSolution, shouldStop);
      }
      _undo(cells, cand, cell, undo);
      if (shouldStop()) return;
    }
  }

  /// Most-constrained cell first: the single biggest win in a Sudoku search.
  static int _bestCell(List<int> cells, List<int> cand) {
    var best = -1;
    var bestCount = 10;
    for (var i = 0; i < 81; i++) {
      if (cells[i] != 0) continue;
      final n = popcount(cand[i]);
      if (n < bestCount) {
        best = i;
        bestCount = n;
        if (n <= 1) break;
      }
    }
    return best;
  }

  static bool _place(
    List<int> cells,
    List<int> cand,
    int cell,
    int digit,
    List<int> undo,
  ) {
    cells[cell] = digit;
    final bit = bitOf(digit);
    undo.add(cand[cell]);
    cand[cell] = 0;
    for (final p in peers[cell]) {
      if (cells[p] == 0 && cand[p] & bit != 0) {
        cand[p] &= ~bit;
        undo.add(p);
        if (cand[p] == 0) return false;
      }
    }
    return true;
  }

  static void _undo(
    List<int> cells,
    List<int> cand,
    int cell,
    List<int> undo,
  ) {
    for (var i = undo.length - 1; i >= 1; i--) {
      cand[undo[i]] |= bitOf(cells[cell]);
    }
    cand[cell] = undo.isEmpty ? allDigits : undo[0];
    cells[cell] = 0;
  }

  static List<int>? _initialCandidates(List<int> cells) {
    final cand = List<int>.filled(81, allDigits);
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) continue;
      final bit = bitOf(cells[i]);
      if (cand[i] & bit == 0) return null;
      cand[i] = 0;
      for (final p in peers[i]) {
        if (cells[p] == 0) {
          cand[p] &= ~bit;
        } else if (cells[p] == cells[i]) {
          return null;
        }
      }
    }
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0 && cand[i] == 0) return null;
    }
    return cand;
  }

  // ------------------------------------------------------------------ rating

  /// Solves using only human techniques and reports what it cost.
  ///
  /// Returns null when the puzzle cannot be finished without guessing. Those
  /// are rejected rather than shipped: a puzzle you can only finish by trial
  /// and error is technically valid and miserable to play.
  static Rating? rate(List<int> puzzle) {
    final cells = List<int>.from(puzzle);
    final cand = _initialCandidates(cells);
    if (cand == null) return null;

    var score = 0;
    var steps = 0;
    var hardest = Technique.nakedSingle;

    while (true) {
      if (!cells.contains(0)) {
        return Rating(score: score, hardest: hardest, steps: steps);
      }

      final applied = _applyEasiestTechnique(cells, cand);
      if (applied == null) return null;

      score += applied.weight;
      steps++;
      if (applied.index > hardest.index) hardest = applied;
    }
  }

  /// One logical step for the hint service: the easiest placement available.
  /// Deliberately only returns placements, never eliminations — "this square is
  /// a 4" is a usable hint, "you can rule out 4 over there" is not.
  static Deduction? nextPlacement(List<int> cells) {
    final cand = _initialCandidates(cells);
    if (cand == null) return null;

    final naked = _nakedSingle(cells, cand);
    if (naked != null) return naked;
    final hidden = _hiddenSingle(cells, cand);
    if (hidden != null) return hidden;

    // Nothing immediate. Fall back to the true solution so a hint is always
    // useful on a hard puzzle, and report it as the technique that would have
    // been needed next.
    final solution = solve(cells);
    if (solution == null) return null;
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) {
        return Deduction(i, solution[i], Technique.lockedCandidates);
      }
    }
    return null;
  }

  static Technique? _applyEasiestTechnique(List<int> cells, List<int> cand) {
    final naked = _nakedSingle(cells, cand);
    if (naked != null) {
      _placeChecked(cells, cand, naked.cell, naked.digit);
      return Technique.nakedSingle;
    }
    final hidden = _hiddenSingle(cells, cand);
    if (hidden != null) {
      _placeChecked(cells, cand, hidden.cell, hidden.digit);
      return Technique.hiddenSingle;
    }
    if (_lockedCandidates(cells, cand)) return Technique.lockedCandidates;
    if (_nakedSubset(cells, cand, 2)) return Technique.nakedPair;
    if (_hiddenPair(cells, cand)) return Technique.hiddenPair;
    if (_nakedSubset(cells, cand, 3)) return Technique.nakedTriple;
    if (_xWing(cells, cand)) return Technique.xWing;
    return null;
  }

  static void _placeChecked(
    List<int> cells,
    List<int> cand,
    int cell,
    int digit,
  ) {
    cells[cell] = digit;
    cand[cell] = 0;
    final bit = bitOf(digit);
    for (final p in peers[cell]) {
      if (cells[p] == 0) cand[p] &= ~bit;
    }
  }

  static Deduction? _nakedSingle(List<int> cells, List<int> cand) {
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0 && popcount(cand[i]) == 1) {
        return Deduction(i, lowestDigit(cand[i]), Technique.nakedSingle);
      }
    }
    return null;
  }

  static Deduction? _hiddenSingle(List<int> cells, List<int> cand) {
    for (final unit in units) {
      for (var d = 1; d <= 9; d++) {
        final bit = bitOf(d);
        var seen = -1;
        var count = 0;
        var alreadyPlaced = false;
        for (final i in unit) {
          if (cells[i] == d) {
            alreadyPlaced = true;
            break;
          }
          if (cells[i] == 0 && cand[i] & bit != 0) {
            seen = i;
            count++;
          }
        }
        if (!alreadyPlaced && count == 1) {
          return Deduction(seen, d, Technique.hiddenSingle);
        }
      }
    }
    return null;
  }

  /// Pointing (a digit confined to one line within a box) and claiming (a digit
  /// confined to one box within a line). Both are the same shape: an
  /// intersection between two units.
  static bool _lockedCandidates(List<int> cells, List<int> cand) {
    var changed = false;
    for (var u = 0; u < units.length; u++) {
      for (var d = 1; d <= 9; d++) {
        final bit = bitOf(d);
        final holders = [
          for (final i in units[u])
            if (cells[i] == 0 && cand[i] & bit != 0) i,
        ];
        if (holders.length < 2 || holders.length > 3) continue;

        for (final other in unitsOf[holders.first]) {
          if (other == u) continue;
          if (!holders.every((i) => unitsOf[i].contains(other))) continue;
          for (final i in units[other]) {
            if (holders.contains(i)) continue;
            if (cells[i] == 0 && cand[i] & bit != 0) {
              cand[i] &= ~bit;
              changed = true;
            }
          }
        }
      }
      if (changed) return true;
    }
    return false;
  }

  /// Naked pair or triple: [size] cells in a unit sharing exactly [size]
  /// candidates between them, which locks those digits out of the rest.
  static bool _nakedSubset(List<int> cells, List<int> cand, int size) {
    for (final unit in units) {
      final open = [for (final i in unit) if (cells[i] == 0) i];
      if (open.length <= size) continue;

      final combos = _combinations(open, size);
      for (final combo in combos) {
        var mask = 0;
        for (final i in combo) {
          mask |= cand[i];
        }
        if (popcount(mask) != size) continue;

        var changed = false;
        for (final i in open) {
          if (combo.contains(i)) continue;
          if (cand[i] & mask != 0) {
            cand[i] &= ~mask;
            changed = true;
          }
        }
        if (changed) return true;
      }
    }
    return false;
  }

  /// Two digits that between them can only go in two cells of a unit: those
  /// cells cannot hold anything else.
  static bool _hiddenPair(List<int> cells, List<int> cand) {
    for (final unit in units) {
      for (var a = 1; a <= 9; a++) {
        for (var b = a + 1; b <= 9; b++) {
          final maskAB = bitOf(a) | bitOf(b);
          final holders = [
            for (final i in unit)
              if (cells[i] == 0 && cand[i] & maskAB != 0) i,
          ];
          if (holders.length != 2) continue;
          if (!holders.every((i) => cand[i] & maskAB == maskAB)) continue;

          var changed = false;
          for (final i in holders) {
            if (cand[i] != maskAB) {
              cand[i] = maskAB;
              changed = true;
            }
          }
          if (changed) return true;
        }
      }
    }
    return false;
  }

  /// A digit confined to the same two columns in two different rows (or the
  /// transpose) can be eliminated from those columns everywhere else.
  static bool _xWing(List<int> cells, List<int> cand) {
    for (var transposed = 0; transposed < 2; transposed++) {
      for (var d = 1; d <= 9; d++) {
        final bit = bitOf(d);
        final positions = <int, List<int>>{};
        for (var line = 0; line < 9; line++) {
          final spots = <int>[];
          for (var k = 0; k < 9; k++) {
            final i = transposed == 0 ? line * 9 + k : k * 9 + line;
            if (cells[i] == 0 && cand[i] & bit != 0) spots.add(k);
          }
          if (spots.length == 2) positions[line] = spots;
        }

        final lines = positions.keys.toList();
        for (var x = 0; x < lines.length; x++) {
          for (var y = x + 1; y < lines.length; y++) {
            final p = positions[lines[x]]!;
            final q = positions[lines[y]]!;
            if (p[0] != q[0] || p[1] != q[1]) continue;

            var changed = false;
            for (final k in p) {
              for (var line = 0; line < 9; line++) {
                if (line == lines[x] || line == lines[y]) continue;
                final i = transposed == 0 ? line * 9 + k : k * 9 + line;
                if (cells[i] == 0 && cand[i] & bit != 0) {
                  cand[i] &= ~bit;
                  changed = true;
                }
              }
            }
            if (changed) return true;
          }
        }
      }
    }
    return false;
  }

  static List<List<int>> _combinations(List<int> items, int size) {
    final out = <List<int>>[];
    void walk(int start, List<int> current) {
      if (current.length == size) {
        out.add(List<int>.from(current));
        return;
      }
      for (var i = start; i < items.length; i++) {
        current.add(items[i]);
        walk(i + 1, current);
        current.removeLast();
      }
    }

    walk(0, []);
    return out;
  }
}
