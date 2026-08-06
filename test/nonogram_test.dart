import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/nonogram/nonogram_generator.dart';
import 'package:puzzle_app/games/nonogram/nonogram_module.dart';
import 'package:puzzle_app/games/nonogram/nonogram_solver.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';

void main() {
  final gen = NonogramGenerator();

  group('clue derivation', () {
    test('reads runs left to right', () {
      expect(NonogramSolver.clueFor([true, true, false, true]), [2, 1]);
      expect(NonogramSolver.clueFor([false, true, false]), [1]);
      expect(NonogramSolver.clueFor([true, true, true]), [3]);
    });

    test('an empty line is a single zero', () {
      expect(NonogramSolver.clueFor([false, false, false]), [0]);
    });
  });

  group('line solver', () {
    List<Cell> unknown(int n) => List<Cell>.filled(n, Cell.unknown);

    test('a full-width block fills the line', () {
      final r = NonogramSolver.solveLine([5], unknown(5));
      expect(r.cells, everyElement(Cell.filled));
    });

    test('an overlap is deduced even when the position is not', () {
      // A block of 3 in a line of 4 must cover the middle two cells.
      final r = NonogramSolver.solveLine([3], unknown(4));
      expect(r.cells[1], Cell.filled);
      expect(r.cells[2], Cell.filled);
      expect(r.cells[0], Cell.unknown);
      expect(r.cells[3], Cell.unknown);
    });

    test('a zero clue empties the line', () {
      final r = NonogramSolver.solveLine([0], unknown(4));
      expect(r.cells, everyElement(Cell.empty));
    });

    test('deduces from what is already known', () {
      final line = unknown(5);
      line[0] = Cell.empty;
      final r = NonogramSolver.solveLine([4], line);
      expect(r.cells.sublist(1), everyElement(Cell.filled));
    });

    test('reports a contradiction instead of guessing', () {
      final line = unknown(3);
      line[1] = Cell.empty;
      final r = NonogramSolver.solveLine([3], line);
      expect(r.contradiction, isTrue);
    });

    test('never contradicts the grid it came from', () {
      // Round-trip: derive clues from a known line, solve, and the result must
      // agree everywhere it is certain.
      final line = [true, false, true, true, false, true];
      final clue = NonogramSolver.clueFor(line);
      final r = NonogramSolver.solveLine(clue, unknown(line.length));
      for (var i = 0; i < line.length; i++) {
        if (r.cells[i] != Cell.unknown) {
          expect(r.cells[i], line[i] ? Cell.filled : Cell.empty);
        }
      }
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('size10', 5150) as NonogramPuzzle;
      final b = await gen.generate('size10', 5150) as NonogramPuzzle;
      expect(a.solution, b.solution);
      expect(a.rowClues, b.rowClues);
    });

    test('clues match the solution exactly', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 2024) as NonogramPuzzle;
        for (var r = 0; r < p.size; r++) {
          expect(
            p.rowClues[r],
            NonogramSolver.clueFor([
              for (var c = 0; c < p.size; c++) p.solution[r * p.size + c],
            ]),
          );
        }
        for (var c = 0; c < p.size; c++) {
          expect(
            p.colClues[c],
            NonogramSolver.clueFor([
              for (var r = 0; r < p.size; r++) p.solution[r * p.size + c],
            ]),
          );
        }
      }
    });

    test('never ships a blank row or column', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 909) as NonogramPuzzle;
        final result = await gen.validate(p);
        if (!result.uniqueSolution) continue;
        for (final clue in [...p.rowClues, ...p.colClues]) {
          expect(clue, isNot([0]));
        }
      }
    });

    test('grid size matches the tier', () async {
      const expected = {'size5': 5, 'size10': 10, 'size15': 15, 'size20': 20};
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 4242) as NonogramPuzzle;
        expect(p.size, expected[tier.id]);
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(File('assets/manifests/nonogram.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, NonogramGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped level is solvable by line logic alone', () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as NonogramPuzzle;
          final where = '${tier.id} level ${level + 1} (seed $seed)';

          final outcome = NonogramSolver.solve(
            width: p.size,
            height: p.size,
            rowClues: p.rowClues,
            colClues: p.colClues,
          );
          expect(outcome.solved, isTrue, reason: '$where needs guessing');

          // Solved by forced deductions only means the solution is unique, and
          // it must be the grid the generator intended.
          for (var i = 0; i < p.solution.length; i++) {
            expect(
              outcome.cells[i],
              p.solution[i] ? Cell.filled : Cell.empty,
              reason: '$where disagrees at cell $i',
            );
          }

          final result = await gen.validate(p);
          expect(result.uniqueSolution, isTrue, reason: where);
          expect(
            result.difficultyScore,
            inInclusiveRange(band.$1, band.$2),
            reason: '$where is filed in the wrong tier',
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  group('module', () {
    final module = NonogramModule();

    test('round-trips board state including crosses', () async {
      final puzzle = await module.generate('size10', 8080);
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'size10',
        levelIndex: 0,
        seed: 8080,
        sessionId: 's1',
      );
      final state = session.boardState as NonogramState;
      state.marks[0] = Cell.filled;
      state.marks[1] = Cell.empty;
      state.crossing = true;

      final restored =
          module.deserialize(session.identityJson(module.serialize(session)));
      final r = restored.boardState as NonogramState;

      expect(r.size, state.size);
      expect(r.solution, state.solution);
      expect(r.marks, state.marks);
      expect(r.crossing, isTrue);
      // Clues are derived on restore, so they must come back identical.
      expect(r.rowClues, state.rowClues);
      expect(r.colClues, state.colClues);
    });

    test('is solved when filled cells match, crosses aside', () async {
      final puzzle = await module.generate('size5', 111) as NonogramPuzzle;
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'size5',
        levelIndex: 0,
        seed: 111,
        sessionId: 's1',
      );
      final state = session.boardState as NonogramState;
      expect(state.isSolved, isFalse);

      for (var i = 0; i < state.solution.length; i++) {
        if (state.solution[i]) state.marks[i] = Cell.filled;
      }
      expect(state.isSolved, isTrue, reason: 'blanks need no crosses');
    });

    test('a hint completes a whole line correctly', () async {
      final puzzle = await module.generate('size5', 222) as NonogramPuzzle;
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'size5',
        levelIndex: 0,
        seed: 222,
        sessionId: 's1',
      );
      final state = session.boardState as NonogramState;

      expect(module.applyHint(session), isNotNull);
      expect(state.isRowComplete(0), isTrue);
      for (var c = 0; c < state.size; c++) {
        expect(
          state.marks[c],
          state.solution[c] ? Cell.filled : Cell.empty,
        );
      }
    });

    test('a hint on a finished board returns null and costs nothing', () async {
      final puzzle = await module.generate('size5', 333) as NonogramPuzzle;
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'size5',
        levelIndex: 0,
        seed: 333,
        sessionId: 's1',
      );
      final state = session.boardState as NonogramState;
      for (var i = 0; i < state.solution.length; i++) {
        state.marks[i] = state.solution[i] ? Cell.filled : Cell.empty;
      }
      expect(module.applyHint(session), isNull);
    });
  });
}
