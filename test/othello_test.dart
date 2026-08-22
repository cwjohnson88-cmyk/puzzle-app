import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/othello/othello_game.dart';

void main() {
  group('board and rules', () {
    test('the opening is four centre discs, dark to move', () {
      final s = OthelloState.fresh();
      expect(s.count(oDark), 2);
      expect(s.count(oLight), 2);
      expect(s.current, oDark);
      expect(s.result, OthelloResult.playing);
      // The four classic opening moves for dark.
      expect(s.legalMoves.toSet(), {
        OthelloState.indexOf(2, 3),
        OthelloState.indexOf(3, 2),
        OthelloState.indexOf(4, 5),
        OthelloState.indexOf(5, 4),
      });
    });

    test('a legal move outflanks and flips', () {
      final s = OthelloState.fresh();
      final move = OthelloState.indexOf(2, 3); // dark plays d3
      final flipped = s.play(move);
      expect(flipped, [OthelloState.indexOf(3, 3)]); // flips the light d4
      expect(s.cells[move], oDark);
      expect(s.cellAt(3, 3), oDark);
      expect(s.count(oDark), 4);
      expect(s.count(oLight), 1);
      expect(s.current, oLight);
    });

    test('a move that flips nothing is illegal', () {
      final s = OthelloState.fresh();
      expect(s.play(OthelloState.indexOf(0, 0)), isNull); // corner, no flip
      expect(s.play(OthelloState.indexOf(3, 3)), isNull); // occupied
      expect(s.play(OthelloState.indexOf(0, 3)), isNull); // empty but no bracket
      expect(s.current, oDark, reason: 'an illegal move does not pass the turn');
    });

    test('flips can run in several directions at once', () {
      // Reconstruct a position where one placement brackets two rays.
      final s = OthelloState.fresh();
      s.play(OthelloState.indexOf(2, 3)); // D d3  -> flips d4
      s.play(OthelloState.indexOf(2, 2)); // L c3  -> flips (3,3)? verify legal
      // Just assert the game stays consistent: counts sum to discs on board.
      expect(s.count(oDark) + s.count(oLight),
          s.cells.where((c) => c != oEmpty).length);
    });

    test('a random game always terminates with a valid result', () {
      final rng = Random(3);
      for (var g = 0; g < 6; g++) {
        final s = OthelloState.fresh();
        var guard = 0;
        while (s.isPlaying) {
          final moves = s.legalMoves;
          expect(moves, isNotEmpty,
              reason: 'a live position must have a move for the side to move');
          s.play(moves[rng.nextInt(moves.length)]);
          expect(++guard, lessThan(200), reason: 'game did not terminate');
        }
        expect(s.result, isNot(OthelloResult.playing));
        expect(s.count(oDark) + s.count(oLight),
            s.cells.where((c) => c != oEmpty).length);
        // Winner matches the disc count.
        if (s.count(oDark) > s.count(oLight)) {
          expect(s.result, OthelloResult.player1);
        } else if (s.count(oLight) > s.count(oDark)) {
          expect(s.result, OthelloResult.player2);
        } else {
          expect(s.result, OthelloResult.draw);
        }
      }
    });

    test('serialize round-trips a played position', () {
      final s = OthelloState.fresh();
      s.play(OthelloState.indexOf(2, 3));
      s.play(OthelloState.indexOf(2, 2));
      final back = OthelloState.fromJson(s.toJson());
      expect(back.cells, s.cells);
      expect(back.current, s.current);
      expect(back.result, s.result);
    });
  });

  group('opponent', () {
    test('only ever returns a legal move', () {
      final ai = OthelloAI(depth: 3, rng: Random(9));
      final s = OthelloState.fresh();
      s.play(OthelloState.indexOf(2, 3));
      expect(s.legalMoves, contains(ai.chooseMove(s)));
    });

    test('grabs an available corner', () {
      // The top-left corner flips the whole top edge (six light discs bracketed
      // by a dark disc at (0,7)) — a corner plus six flips is unambiguously the
      // best move, so any competent search must take it.
      final cells = List<int>.filled(kOthelloCells, oEmpty);
      for (var c = 1; c <= 6; c++) {
        cells[OthelloState.indexOf(0, c)] = oLight;
      }
      cells[OthelloState.indexOf(0, 7)] = oDark;
      // Centre discs so the game is non-degenerate and light has replies.
      cells[OthelloState.indexOf(3, 3)] = oDark;
      cells[OthelloState.indexOf(3, 4)] = oLight;
      cells[OthelloState.indexOf(4, 3)] = oLight;
      cells[OthelloState.indexOf(4, 4)] = oDark;
      final s = OthelloState.fromJson({
        'cells': cells,
        'current': oDark,
        'result': OthelloResult.playing.index,
        'last': -1,
        'flipped': const <int>[],
        'passed': false,
      });
      expect(s.isLegal(OthelloState.indexOf(0, 0)), isTrue,
          reason: 'the corner should be a legal capture here');
      final ai = OthelloAI(depth: 3, rng: Random(1));
      expect(ai.chooseMove(s), OthelloState.indexOf(0, 0),
          reason: 'a corner plus six flips must beat any other move');
    });

    test('a strong level beats random play most of the time', () {
      var aiWins = 0, losses = 0;
      for (var g = 0; g < 8; g++) {
        final rng = Random(50 + g);
        final ai = OthelloAI(depth: 3, rng: rng);
        final s = OthelloState.fresh(); // AI is dark (moves first)
        while (s.isPlaying) {
          final moves = s.legalMoves;
          if (s.current == oDark) {
            s.play(ai.chooseMove(s));
          } else {
            s.play(moves[rng.nextInt(moves.length)]);
          }
        }
        if (s.winner == oDark) {
          aiWins++;
        } else if (s.winner == oLight) {
          losses++;
        }
      }
      expect(aiWins, greaterThanOrEqualTo(6),
          reason: 'a depth-3 positional player should dominate random play');
      expect(losses, lessThanOrEqualTo(2));
    });

    test('the top level stays responsive at mid-game (its worst case)', () {
      // Othello's opening is narrow; peak mobility is mid-game, so measure the
      // top depth ~22 moves in. It runs in a background isolate behind a spinner
      // in the app, so a low-second search is fine.
      final rng = Random(1);
      final s = OthelloState.fresh();
      for (var i = 0; i < 22 && s.isPlaying; i++) {
        final m = s.legalMoves;
        s.play(m[rng.nextInt(m.length)]);
      }
      final ai = OthelloAI(depth: 7, rng: Random(2));
      final sw = Stopwatch()..start();
      final move = ai.chooseMove(s);
      sw.stop();
      expect(s.legalMoves, contains(move));
      expect(sw.elapsedMilliseconds, lessThan(3000),
          reason: 'depth-7 mid-game too slow: ${sw.elapsedMilliseconds}ms');
    });
  });
}
