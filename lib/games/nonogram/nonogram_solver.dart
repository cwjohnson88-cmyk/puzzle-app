/// Nonogram line solver. Pure Dart — no Flutter imports.
///
/// Used by the build tool to prove a puzzle has exactly one solution and to
/// measure how much work it takes, and by the app to serve a hint. One
/// implementation, so the two can never disagree (§9).
library;

/// What is known about a cell.
enum Cell { unknown, filled, empty }

class LineResult {
  final List<Cell> cells;

  /// True when the clue cannot be satisfied by the current state at all.
  final bool contradiction;

  const LineResult(this.cells, {this.contradiction = false});
}

class SolveOutcome {
  /// Fully determined by line logic alone.
  final bool solved;

  /// Sweeps over every row and column that were needed.
  final int passes;

  /// Cells the solver deduced, in deduction order. The hint walks this.
  final List<int> order;

  final List<Cell> cells;

  const SolveOutcome({
    required this.solved,
    required this.passes,
    required this.order,
    required this.cells,
  });
}

abstract final class NonogramSolver {
  /// Tightens one line as far as logic allows.
  ///
  /// Works by intersecting every arrangement of the clue that is consistent
  /// with what is already known: a cell filled in all of them must be filled,
  /// one empty in all of them must be empty, and anything else stays unknown.
  static LineResult solveLine(List<int> clue, List<Cell> line) {
    final n = line.length;
    final alwaysFilled = List<bool>.filled(n, true);
    final alwaysEmpty = List<bool>.filled(n, true);
    var any = false;

    void walk(int clueIndex, int start, List<bool> filled) {
      if (clueIndex == clue.length) {
        // Everything left must be empty.
        for (var i = start; i < n; i++) {
          if (line[i] == Cell.filled) return;
        }
        any = true;
        for (var i = 0; i < n; i++) {
          if (filled[i]) {
            alwaysEmpty[i] = false;
          } else {
            alwaysFilled[i] = false;
          }
        }
        return;
      }

      final block = clue[clueIndex];
      for (var pos = start; pos + block <= n; pos++) {
        // Gap before this block must be empty.
        var gapOk = true;
        for (var i = start; i < pos; i++) {
          if (line[i] == Cell.filled) {
            gapOk = false;
            break;
          }
        }
        if (!gapOk) break; // a filled cell was skipped; no later position works

        var blockOk = true;
        for (var i = pos; i < pos + block; i++) {
          if (line[i] == Cell.empty) {
            blockOk = false;
            break;
          }
        }
        if (!blockOk) continue;

        // The separator after the block must not be a filled cell.
        final after = pos + block;
        if (after < n && line[after] == Cell.filled) continue;

        for (var i = pos; i < after; i++) {
          filled[i] = true;
        }
        walk(clueIndex + 1, after + 1, filled);
        for (var i = pos; i < after; i++) {
          filled[i] = false;
        }
      }
    }

    walk(0, 0, List<bool>.filled(n, false));

    if (!any) return LineResult(line, contradiction: true);

    final out = List<Cell>.from(line);
    for (var i = 0; i < n; i++) {
      if (alwaysFilled[i]) {
        out[i] = Cell.filled;
      } else if (alwaysEmpty[i]) {
        out[i] = Cell.empty;
      }
    }
    return LineResult(out);
  }

  /// Solves as far as line logic goes, sweeping rows and columns until nothing
  /// changes.
  ///
  /// A puzzle that finishes this way is both uniquely solvable and solvable
  /// without guessing — the two things §13 actually cares about. One that
  /// stalls is rejected rather than shipped.
  static SolveOutcome solve({
    required int width,
    required int height,
    required List<List<int>> rowClues,
    required List<List<int>> colClues,
    List<Cell>? start,
  }) {
    final cells = start != null
        ? List<Cell>.from(start)
        : List<Cell>.filled(width * height, Cell.unknown);
    final order = <int>[];
    var passes = 0;

    while (true) {
      var changed = false;
      passes++;

      for (var r = 0; r < height; r++) {
        final line = [for (var c = 0; c < width; c++) cells[r * width + c]];
        final result = solveLine(rowClues[r], line);
        if (result.contradiction) {
          return SolveOutcome(
            solved: false,
            passes: passes,
            order: order,
            cells: cells,
          );
        }
        for (var c = 0; c < width; c++) {
          if (result.cells[c] != line[c]) {
            cells[r * width + c] = result.cells[c];
            order.add(r * width + c);
            changed = true;
          }
        }
      }

      for (var c = 0; c < width; c++) {
        final line = [for (var r = 0; r < height; r++) cells[r * width + c]];
        final result = solveLine(colClues[c], line);
        if (result.contradiction) {
          return SolveOutcome(
            solved: false,
            passes: passes,
            order: order,
            cells: cells,
          );
        }
        for (var r = 0; r < height; r++) {
          if (result.cells[r] != line[r]) {
            cells[r * width + c] = result.cells[r];
            order.add(r * width + c);
            changed = true;
          }
        }
      }

      if (!changed) break;
      if (passes > 200) break; // cannot happen; a guard, not a policy
    }

    final solved = !cells.contains(Cell.unknown);
    return SolveOutcome(
      solved: solved,
      passes: passes,
      order: order,
      cells: cells,
    );
  }

  /// Clue list for one line of a finished grid.
  static List<int> clueFor(List<bool> line) {
    final clue = <int>[];
    var run = 0;
    for (final filled in line) {
      if (filled) {
        run++;
      } else if (run > 0) {
        clue.add(run);
        run = 0;
      }
    }
    if (run > 0) clue.add(run);
    // An empty line is written as a single zero, which is how players read it.
    return clue.isEmpty ? [0] : clue;
  }
}
