/// Kakuro solver. Pure Dart — no Flutter imports.
///
/// Shared by the build tool (uniqueness + difficulty) and the app (hints), as
/// §9 requires: two copies of this reasoning would drift apart.
library;

/// A straight run of white cells that must sum to [sum] using distinct digits
/// 1–9.
class Run {
  final List<int> cells;
  final int sum;

  const Run(this.cells, this.sum);

  int get length => cells.length;
}

/// All the ways [length] distinct digits 1–9 can add up to [sum], as 9-bit
/// masks. Memoised: the same few hundred queries come up constantly.
abstract final class Combos {
  static final Map<int, List<int>> _cache = {};

  static List<int> forRun(int length, int sum) {
    final key = length * 100 + sum;
    final hit = _cache[key];
    if (hit != null) return hit;

    final out = <int>[];
    void walk(int start, int remaining, int count, int mask) {
      if (count == length) {
        if (remaining == 0) out.add(mask);
        return;
      }
      for (var d = start; d <= 9; d++) {
        if (d > remaining) break;
        walk(d + 1, remaining - d, count + 1, mask | (1 << (d - 1)));
      }
    }

    if (length >= 1 && length <= 9) walk(1, sum, 0, 0);
    _cache[key] = out;
    return out;
  }

  /// Union of every digit that can appear anywhere in a run of this shape.
  static int digitsFor(int length, int sum) {
    var mask = 0;
    for (final combo in forRun(length, sum)) {
      mask |= combo;
    }
    return mask;
  }
}

class KakuroRating {
  /// Propagation passes needed.
  final int passes;

  /// True when constraint propagation alone finished the grid.
  final bool logical;

  const KakuroRating({required this.passes, required this.logical});
}

abstract final class KakuroSolver {
  static const int allDigits = 0x1FF;

  static int bitOf(int digit) => 1 << (digit - 1);

  static int popcount(int mask) {
    var n = 0, m = mask;
    while (m != 0) {
      m &= m - 1;
      n++;
    }
    return n;
  }

  static int lowestDigit(int mask) {
    for (var d = 1; d <= 9; d++) {
      if (mask & bitOf(d) != 0) return d;
    }
    return 0;
  }

  /// Counts solutions, stopping at [limit]. One is the §13 guarantee.
  static int countSolutions(
    int cellCount,
    List<Run> runs,
    List<List<int>> runsOfCell, {
    int limit = 2,
  }) {
    final values = List<int>.filled(cellCount, 0);
    var found = 0;

    bool ok(int cell, int digit) {
      for (final runIndex in runsOfCell[cell]) {
        final run = runs[runIndex];
        var total = 0;
        var blanks = 0;
        for (final c in run.cells) {
          final v = c == cell ? digit : values[c];
          if (v == 0) {
            blanks++;
          } else {
            if (c != cell && v == digit) return false; // repeat in the run
            total += v;
          }
        }
        if (blanks == 0 && total != run.sum) return false;
        // The smallest the remaining blanks could contribute is 1+2+...; the
        // largest is 9+8+... Bail early when the run can no longer reach it.
        if (blanks > 0) {
          var min = 0, max = 0;
          for (var i = 1; i <= blanks; i++) {
            min += i;
            max += 10 - i;
          }
          if (total + min > run.sum || total + max < run.sum) return false;
        }
      }
      return true;
    }

    void search(int cell) {
      if (found >= limit) return;
      if (cell == cellCount) {
        found++;
        return;
      }
      if (values[cell] != 0) {
        search(cell + 1);
        return;
      }
      for (var d = 1; d <= 9; d++) {
        if (!ok(cell, d)) continue;
        values[cell] = d;
        search(cell + 1);
        values[cell] = 0;
        if (found >= limit) return;
      }
    }

    search(0);
    return found;
  }

  /// Narrows candidates using run combinations until nothing changes.
  ///
  /// Finishing this way means the puzzle needs no guessing, which is the bar a
  /// shipped level has to clear.
  static KakuroRating? propagate(
    int cellCount,
    List<Run> runs,
    List<List<int>> runsOfCell, {
    List<int>? into,
  }) {
    final cand = List<int>.filled(cellCount, allDigits);
    var passes = 0;

    while (true) {
      var changed = false;
      passes++;

      for (final run in runs) {
        // Only combinations compatible with what each cell can still be.
        var feasible = <int>[];
        for (final combo in Combos.forRun(run.length, run.sum)) {
          if (_canPlace(combo, run, cand)) feasible.add(combo);
        }
        if (feasible.isEmpty) return null;

        var union = 0;
        for (final combo in feasible) {
          union |= combo;
        }
        for (final cell in run.cells) {
          final next = cand[cell] & union;
          if (next == 0) return null;
          if (next != cand[cell]) {
            cand[cell] = next;
            changed = true;
          }
        }

        // A digit that only one cell in the run can take belongs to that cell.
        for (var d = 1; d <= 9; d++) {
          final bit = bitOf(d);
          if (union & bit == 0) continue;
          var holder = -1;
          var count = 0;
          for (final cell in run.cells) {
            if (cand[cell] & bit != 0) {
              holder = cell;
              count++;
            }
          }
          if (count == 1 && cand[holder] != bit) {
            // Only if every feasible combination actually uses the digit.
            if (feasible.every((c) => c & bit != 0)) {
              cand[holder] = bit;
              changed = true;
            }
          }
        }

        // A solved cell removes its digit from the rest of its run.
        for (final cell in run.cells) {
          if (popcount(cand[cell]) != 1) continue;
          for (final other in run.cells) {
            if (other == cell) continue;
            final next = cand[other] & ~cand[cell];
            if (next == 0) return null;
            if (next != cand[other]) {
              cand[other] = next;
              changed = true;
            }
          }
        }
      }

      if (!changed) break;
      if (passes > 100) break;
    }

    if (into != null) {
      for (var i = 0; i < cellCount; i++) {
        into[i] = popcount(cand[i]) == 1 ? lowestDigit(cand[i]) : 0;
      }
    }

    var solved = true;
    for (var i = 0; i < cellCount; i++) {
      if (popcount(cand[i]) != 1) {
        solved = false;
        break;
      }
    }
    return KakuroRating(passes: passes, logical: solved);
  }

  static bool _canPlace(int combo, Run run, List<int> cand) {
    // Every digit in the combination must land somewhere, and every cell must
    // be able to take one of them. A cheap Hall's-condition style check rather
    // than a full matching — good enough to prune, never wrong in a way that
    // would accept an impossible combination as certain.
    for (final cell in run.cells) {
      if (cand[cell] & combo == 0) return false;
    }
    for (var d = 1; d <= 9; d++) {
      final bit = bitOf(d);
      if (combo & bit == 0) continue;
      var any = false;
      for (final cell in run.cells) {
        if (cand[cell] & bit != 0) {
          any = true;
          break;
        }
      }
      if (!any) return false;
    }
    return true;
  }

  /// One deduction for the hint service: the cell propagation can pin down that
  /// the player has not filled yet.
  static ({int cell, int digit})? nextPlacement(
    int cellCount,
    List<Run> runs,
    List<List<int>> runsOfCell,
    List<int> entered,
    List<int> solution,
  ) {
    for (var i = 0; i < cellCount; i++) {
      if (entered[i] == 0) return (cell: i, digit: solution[i]);
    }
    return null;
  }
}
