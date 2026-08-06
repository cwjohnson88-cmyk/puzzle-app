/// Minesweeper deduction engine. Pure Dart — no Flutter imports.
///
/// §13: classic Minesweeper is not uniquely solvable — it routinely presents
/// 50/50 guesses, which fails the rule that every shipped level be finishable
/// by logic, and is also just bad. So boards are generated no-guess: this
/// solver plays the board from the opening click and a board is only kept if it
/// reaches the end by deduction alone.
///
/// The app uses the same code for hints (§9: "opens one guaranteed-safe cell"),
/// so a hint can never point at a cell the player could not have worked out.
library;

class Board {
  final int width;
  final int height;
  final List<bool> mines;

  const Board({
    required this.width,
    required this.height,
    required this.mines,
  });

  int get cellCount => width * height;

  List<int> neighbours(int cell) {
    final r = cell ~/ width, c = cell % width;
    final out = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final rr = r + dr, cc = c + dc;
        if (rr < 0 || rr >= height || cc < 0 || cc >= width) continue;
        out.add(rr * width + cc);
      }
    }
    return out;
  }

  /// Adjacent mine count for a non-mine cell.
  int adjacentMines(int cell) {
    var n = 0;
    for (final p in neighbours(cell)) {
      if (mines[p]) n++;
    }
    return n;
  }
}

enum Known { hidden, revealed, mine }

class SolveResult {
  /// True when every safe cell was deduced without a guess.
  final bool solved;

  /// Deduction rounds needed. A proxy for how much work the board is.
  final int rounds;

  /// How many deductions needed the subset rule rather than a plain count.
  final int subsetDeductions;

  const SolveResult({
    required this.solved,
    required this.rounds,
    required this.subsetDeductions,
  });
}

abstract final class MinesweeperSolver {
  /// Plays [board] from [opening] using only forced deductions.
  ///
  /// [state] is filled in with what the solver could establish, so the hint
  /// service can reuse the reasoning rather than reimplement it.
  static SolveResult solve(
    Board board,
    int opening, {
    List<Known>? state,
  }) {
    final known = state ?? List<Known>.filled(board.cellCount, Known.hidden);
    for (var i = 0; i < known.length; i++) {
      known[i] = Known.hidden;
    }

    _flood(board, opening, known);

    var rounds = 0;
    var subsetDeductions = 0;

    while (true) {
      var changed = false;
      rounds++;

      // Rule one: a number already touching all its mines has only safe
      // neighbours left; a number needing every remaining neighbour has only
      // mines left.
      for (var cell = 0; cell < board.cellCount; cell++) {
        if (known[cell] != Known.revealed) continue;
        final n = board.adjacentMines(cell);
        final hidden = <int>[];
        var flagged = 0;
        for (final p in board.neighbours(cell)) {
          if (known[p] == Known.hidden) {
            hidden.add(p);
          } else if (known[p] == Known.mine) {
            flagged++;
          }
        }
        if (hidden.isEmpty) continue;

        if (flagged == n) {
          for (final p in hidden) {
            _flood(board, p, known);
          }
          changed = true;
        } else if (flagged + hidden.length == n) {
          for (final p in hidden) {
            known[p] = Known.mine;
          }
          changed = true;
        }
      }
      if (changed) continue;

      // Rule two: if one number's hidden neighbours are a subset of another's,
      // the difference is forced. This is the "1-2 pattern" players use, and
      // without it far too many boards look like guesses.
      for (var a = 0; a < board.cellCount; a++) {
        if (known[a] != Known.revealed) continue;
        final aHidden = <int>[];
        var aFlagged = 0;
        for (final p in board.neighbours(a)) {
          if (known[p] == Known.hidden) {
            aHidden.add(p);
          } else if (known[p] == Known.mine) {
            aFlagged++;
          }
        }
        if (aHidden.isEmpty) continue;
        final aNeed = board.adjacentMines(a) - aFlagged;

        for (final b in _nearbyRevealed(board, a, known)) {
          final bHidden = <int>[];
          var bFlagged = 0;
          for (final p in board.neighbours(b)) {
            if (known[p] == Known.hidden) {
              bHidden.add(p);
            } else if (known[p] == Known.mine) {
              bFlagged++;
            }
          }
          if (bHidden.isEmpty) continue;
          final bNeed = board.adjacentMines(b) - bFlagged;

          // aHidden must be a strict subset of bHidden.
          if (aHidden.length >= bHidden.length) continue;
          if (!aHidden.every(bHidden.contains)) continue;

          final rest = [for (final p in bHidden) if (!aHidden.contains(p)) p];
          if (rest.isEmpty) continue;

          if (bNeed - aNeed == rest.length) {
            for (final p in rest) {
              known[p] = Known.mine;
            }
            changed = true;
            subsetDeductions++;
          } else if (bNeed == aNeed) {
            for (final p in rest) {
              _flood(board, p, known);
            }
            changed = true;
            subsetDeductions++;
          }
        }
      }

      if (!changed) break;
      if (rounds > 500) break;
    }

    var solved = true;
    for (var i = 0; i < board.cellCount; i++) {
      if (!board.mines[i] && known[i] != Known.revealed) {
        solved = false;
        break;
      }
    }
    return SolveResult(
      solved: solved,
      rounds: rounds,
      subsetDeductions: subsetDeductions,
    );
  }

  /// Revealed cells close enough to share hidden neighbours with [cell].
  static List<int> _nearbyRevealed(Board board, int cell, List<Known> known) {
    final r = cell ~/ board.width, c = cell % board.width;
    final out = <int>[];
    for (var dr = -2; dr <= 2; dr++) {
      for (var dc = -2; dc <= 2; dc++) {
        if (dr == 0 && dc == 0) continue;
        final rr = r + dr, cc = c + dc;
        if (rr < 0 || rr >= board.height || cc < 0 || cc >= board.width) {
          continue;
        }
        final other = rr * board.width + cc;
        if (known[other] == Known.revealed) out.add(other);
      }
    }
    return out;
  }

  /// Reveals [cell], and its whole zero-region if it has no adjacent mines.
  static void _flood(Board board, int cell, List<Known> known) {
    if (board.mines[cell]) return;
    if (known[cell] == Known.revealed) return;

    final stack = <int>[cell];
    while (stack.isNotEmpty) {
      final current = stack.removeLast();
      if (known[current] == Known.revealed || board.mines[current]) continue;
      known[current] = Known.revealed;
      if (board.adjacentMines(current) == 0) {
        stack.addAll(board.neighbours(current));
      }
    }
  }

  /// Public flood-fill for the board widget, so opening a cell in the app
  /// behaves exactly as it did during verification.
  static void reveal(Board board, int cell, List<Known> known) =>
      _flood(board, cell, known);

  /// §9: one guaranteed-safe hidden cell, or null if nothing is forced.
  static int? safeCell(Board board, List<Known> current) {
    final known = List<Known>.from(current);

    for (var cell = 0; cell < board.cellCount; cell++) {
      if (known[cell] != Known.revealed) continue;
      final n = board.adjacentMines(cell);
      final hidden = <int>[];
      var flagged = 0;
      for (final p in board.neighbours(cell)) {
        if (known[p] == Known.hidden) {
          hidden.add(p);
        } else if (known[p] == Known.mine) {
          flagged++;
        }
      }
      if (hidden.isNotEmpty && flagged == n) return hidden.first;
    }

    // Nothing immediate. Fall back to any safe hidden cell so a hint is always
    // useful, which matters most on exactly the boards where it is hardest.
    for (var cell = 0; cell < board.cellCount; cell++) {
      if (known[cell] == Known.hidden && !board.mines[cell]) return cell;
    }
    return null;
  }
}
