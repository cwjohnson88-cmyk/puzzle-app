import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/connectfour/connectfour_game.dart';

/// Drops each column in turn, letting the board alternate players. Returns the
/// state for chaining.
ConnectFourState _play(ConnectFourState s, List<int> cols) {
  for (final c in cols) {
    final row = s.drop(c);
    expect(row, isNotNull, reason: 'illegal drop into $c');
  }
  return s;
}

/// True if the board holds any four-in-a-row, found independently of the
/// board's own incremental detector.
bool _hasAnyWin(List<int> cells) {
  for (var r = 0; r < kC4Rows; r++) {
    for (var c = 0; c < kC4Cols; c++) {
      final v = cells[ConnectFourState.indexOf(r, c)];
      if (v == c4Empty) continue;
      if (ConnectFourState.winningLineThrough(cells, r, c, v) != null) {
        return true;
      }
    }
  }
  return false;
}

void main() {
  group('board and rules', () {
    test('a fresh board is empty and player one is to move', () {
      final s = ConnectFourState.fresh();
      expect(s.cells.where((v) => v != c4Empty), isEmpty);
      expect(s.current, 1);
      expect(s.result, C4Result.playing);
      expect(s.legalColumns, [0, 1, 2, 3, 4, 5, 6]);
    });

    test('discs fall to the lowest empty row', () {
      final s = ConnectFourState.fresh();
      expect(s.drop(3), kC4Rows - 1); // first lands on the floor
      expect(s.drop(3), kC4Rows - 2); // second stacks on top
      expect(s.cellAt(kC4Rows - 1, 3), 1);
      expect(s.cellAt(kC4Rows - 2, 3), 2);
    });

    test('a full column refuses more discs', () {
      final s = ConnectFourState.fresh();
      for (var i = 0; i < kC4Rows; i++) {
        expect(s.drop(0), isNotNull);
      }
      expect(s.canDrop(0), isFalse);
      expect(s.drop(0), isNull);
      expect(s.legalColumns, isNot(contains(0)));
    });

    test('four across wins for player one', () {
      // P1 takes 0,1,2,3 on the floor; P2 answers up on column 6.
      final s = ConnectFourState.fresh();
      _play(s, [0, 6, 1, 6, 2, 6, 3]);
      expect(s.result, C4Result.player1);
      expect(s.winner, 1);
      expect(s.winningLine.length, 4);
      expect(s.isOver, isTrue);
      expect(s.drop(5), isNull, reason: 'no moves after a win');
    });

    test('four up a column wins', () {
      final s = ConnectFourState.fresh();
      _play(s, [2, 3, 2, 3, 2, 3, 2]);
      expect(s.result, C4Result.player1);
      expect(s.winningLine.length, 4);
    });

    test('a rising diagonal wins', () {
      // Build a ↗ diagonal for player 1 at (5,0)(4,1)(3,2)(2,3).
      final s = ConnectFourState.fresh();
      _play(s, [
        0, // P1 (5,0)
        1, // P2 (5,1)
        1, // P1 (4,1)
        2, // P2 (5,2)
        3, // P1 (5,3)  filler
        2, // P2 (4,2)
        2, // P1 (3,2)
        3, // P2 (4,3)
        4, // P1 (5,4)  filler
        3, // P2 (3,3) filler
        3, // P1 (2,3) completes (5,0)(4,1)(3,2)(2,3)
      ]);
      expect(s.winner, 1, reason: 'diagonal not detected');
      expect(s.winningLine.length, 4);
    });

    test('a full board with no line is a draw', () {
      // A pattern with a maximum run of two in every direction, so the full
      // board holds no four. Guarded below by an independent scan.
      int colour(int r, int c) => ((c + (r ~/ 2)) % 2) + 1;
      final cells = <int>[
        for (var r = 0; r < kC4Rows; r++)
          for (var c = 0; c < kC4Cols; c++) colour(r, c),
      ];
      expect(_hasAnyWin(cells), isFalse, reason: 'draw fixture is not drawn');

      // Empty the top of the last column and replay that final disc through the
      // real drop path, which is where the draw result is set.
      final last = ConnectFourState.indexOf(0, kC4Cols - 1);
      final lastColour = cells[last];
      cells[last] = c4Empty;
      final s = ConnectFourState.fromJson({
        'cells': cells,
        'current': lastColour,
        'result': C4Result.playing.index,
        'line': const <int>[],
        'lastCol': -1,
        'lastRow': -1,
        'moves': kC4Cells - 1,
      });
      expect(s.drop(kC4Cols - 1), 0);
      expect(s.result, C4Result.draw);
      expect(s.winner, isNull);
    });

    test('serialize round-trips a played position', () {
      final s = ConnectFourState.fresh();
      _play(s, [3, 3, 4, 2, 5]);
      final back = ConnectFourState.fromJson(s.toJson());
      expect(back.cells, s.cells);
      expect(back.current, s.current);
      expect(back.result, s.result);
      expect(back.moveCount, s.moveCount);
    });
  });

  group('opponent', () {
    test('takes a win in hand at every difficulty', () {
      // P1 holds 0,1,2 on the floor and it is P1 to move; column 3 wins.
      final s = ConnectFourState.fresh();
      _play(s, [0, 6, 1, 6, 2, 5]); // ends with P1 to move
      expect(s.current, 1);
      for (final blunder in [0.0, 0.5, 0.9]) {
        final ai = ConnectFourAI(depth: 1, blunderChance: blunder, rng: Random(1));
        expect(ai.chooseColumn(s), 3, reason: 'missed a winning move');
      }
    });

    test('blocks an immediate loss', () {
      // P2 holds 0,1,2 on the floor and it is P1 to move; P1 must block at 3.
      final s = ConnectFourState.fresh();
      _play(s, [5, 0, 5, 1, 6, 2]); // P1 fillers on 5,5,6; P2 builds 0,1,2
      expect(s.current, 1);
      final ai = ConnectFourAI(depth: 4, rng: Random(2));
      expect(ai.chooseColumn(s), 3, reason: 'walked into a loss');
    });

    test('only ever returns a legal column', () {
      final ai = ConnectFourAI(depth: 4, rng: Random(7));
      // A scattered, still-live mid-game board.
      final s = ConnectFourState.fresh();
      _play(s, [3, 3, 3, 2, 4, 2, 5, 1, 0, 6]);
      expect(s.isPlaying, isTrue);
      expect(s.legalColumns, contains(ai.chooseColumn(s)));
    });

    test('the top level searches deep but stays responsive', () {
      // The opening is where the branching is widest and the search slowest;
      // if the top level is fast enough here it is fast enough everywhere. The
      // AI also runs behind a ~450ms "thinking" pause in the UI.
      final ai = ConnectFourAI(depth: 10, rng: Random(4));
      final s = ConnectFourState.fresh();
      final sw = Stopwatch()..start();
      final col = ai.chooseColumn(s);
      sw.stop();
      expect(s.legalColumns, contains(col));
      expect(sw.elapsedMilliseconds, lessThan(1500),
          reason: 'depth-10 opening too slow: ${sw.elapsedMilliseconds}ms');
    });

    test('a deeper level dominates a shallow one', () {
      // The computer plays second in a real game (the human starts), so this
      // pits a strong second player against a weak first player: it must not be
      // a pushover even from behind the first-move advantage.
      var strongScore = 0;
      for (var g = 0; g < 6; g++) {
        final weak = ConnectFourAI(depth: 1, blunderChance: 0.4, rng: Random(g));
        final strong = ConnectFourAI(depth: 8, rng: Random(100 + g));
        final s = ConnectFourState.fresh(); // player 1 (weak) starts
        while (s.isPlaying) {
          s.drop(s.current == 1 ? weak.chooseColumn(s) : strong.chooseColumn(s));
        }
        if (s.winner == 2) strongScore++;
      }
      expect(strongScore, greaterThanOrEqualTo(5),
          reason: 'a depth-8 second player should beat a weak first player');
    });

    test('a strong level never loses to random play', () {
      var aiWins = 0, losses = 0, draws = 0;
      for (var game = 0; game < 10; game++) {
        final rng = Random(100 + game);
        final ai = ConnectFourAI(depth: 4, rng: rng);
        final s = ConnectFourState.fresh(); // AI is player 1
        while (s.isPlaying) {
          if (s.current == 1) {
            s.drop(ai.chooseColumn(s));
          } else {
            final legal = s.legalColumns;
            s.drop(legal[rng.nextInt(legal.length)]);
          }
        }
        if (s.winner == 1) {
          aiWins++;
        } else if (s.winner == 2) {
          losses++;
        } else {
          draws++;
        }
      }
      expect(losses, 0, reason: 'a depth-4 opponent lost to random moves');
      expect(aiWins, greaterThanOrEqualTo(8),
          reason: 'expected the strong level to dominate random play');
      expect(draws, lessThanOrEqualTo(2));
    });
  });
}
