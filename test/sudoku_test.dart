import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_solver.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/util/prng.dart';

List<int> parse(String s) => [
      for (final ch in s.replaceAll(RegExp(r'[^0-9.]'), '').split(''))
        ch == '.' ? 0 : int.parse(ch),
    ];

void main() {
  final gen = SudokuGenerator();

  group('solver', () {
    test('builds a valid complete grid', () {
      final grid = SudokuSolver.fullGrid(Prng(12345));
      expect(grid.length, 81);
      expect(grid.contains(0), isFalse);
      for (final unit in units) {
        expect(unit.map((i) => grid[i]).toSet().length, 9);
      }
    });

    test('the same stream always builds the same grid', () {
      expect(
        SudokuSolver.fullGrid(Prng(777)),
        SudokuSolver.fullGrid(Prng(777)),
      );
      expect(
        SudokuSolver.fullGrid(Prng(777)),
        isNot(SudokuSolver.fullGrid(Prng(778))),
      );
    });

    test('finds the single solution of a known puzzle', () {
      final puzzle = parse(
        '53..7....'
        '6..195...'
        '.98....6.'
        '8...6...3'
        '4..8.3..1'
        '7...2...6'
        '.6....28.'
        '...419..5'
        '....8..79',
      );
      expect(SudokuSolver.countSolutions(puzzle), 1);

      final solved = SudokuSolver.solve(puzzle)!;
      expect(solved.contains(0), isFalse);
      for (final unit in units) {
        expect(unit.map((i) => solved[i]).toSet().length, 9);
      }
      // The givens must survive untouched.
      for (var i = 0; i < 81; i++) {
        if (puzzle[i] != 0) expect(solved[i], puzzle[i]);
      }
    });

    test('an under-constrained grid is caught as non-unique', () {
      final puzzle = List<int>.filled(81, 0);
      expect(SudokuSolver.countSolutions(puzzle), 2, reason: 'stops at limit');
    });

    test('a contradictory grid has no solution', () {
      final puzzle = List<int>.filled(81, 0);
      puzzle[0] = 5;
      puzzle[1] = 5;
      expect(SudokuSolver.countSolutions(puzzle), 0);
      expect(SudokuSolver.solve(puzzle), isNull);
    });

    test('rates an easy puzzle as singles-only', () {
      final puzzle = parse(
        '53..7....'
        '6..195...'
        '.98....6.'
        '8...6...3'
        '4..8.3..1'
        '7...2...6'
        '.6....28.'
        '...419..5'
        '....8..79',
      );
      final rating = SudokuSolver.rate(puzzle)!;
      expect(rating.steps, greaterThan(40));
      expect(
        rating.hardest.index,
        lessThanOrEqualTo(Technique.hiddenSingle.index),
      );
    });

    test('nextPlacement only ever proposes the correct digit', () {
      final solution = SudokuSolver.fullGrid(Prng(9090));
      final puzzle = List<int>.from(solution);
      // Blank a scattering of cells; every deduction must match the solution.
      for (var i = 0; i < 81; i += 3) {
        puzzle[i] = 0;
      }
      for (var n = 0; n < 20; n++) {
        final d = SudokuSolver.nextPlacement(puzzle);
        if (d == null) break;
        expect(d.digit, solution[d.cell]);
        puzzle[d.cell] = d.digit;
      }
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('hard', 4242) as SudokuPuzzle;
      final b = await gen.generate('hard', 4242) as SudokuPuzzle;
      expect(a.givens, b.givens);
      expect(a.solution, b.solution);
    });

    test('a generator version bump would change the puzzle', () {
      expect(
        Prng.stream(4242, 1, 'hard').nextUint32(),
        isNot(Prng.stream(4242, 2, 'hard').nextUint32()),
      );
    });

    test('givens are always consistent with the solution', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 31337) as SudokuPuzzle;
        for (var i = 0; i < 81; i++) {
          if (p.givens[i] != 0) expect(p.givens[i], p.solution[i]);
        }
        expect(SudokuSolver.solve(p.givens), p.solution);
      }
    });

    test('harder tiers really are harder, not just emptier', () async {
      final scores = <String, int>{};
      for (final tier in gen.tiers) {
        var total = 0;
        for (var s = 1; s <= 20; s++) {
          final p = await gen.generate(tier.id, s * 7919) as SudokuPuzzle;
          total += SudokuSolver.rate(p.givens)?.score ?? 0;
        }
        scores[tier.id] = total ~/ 20;
      }
      expect(scores['easy']!, lessThan(scores['medium']!));
      expect(scores['medium']!, lessThan(scores['hard']!));
      expect(scores['hard']!, lessThan(scores['expert']!));
    });

    test('symmetric tiers dig symmetrically', () async {
      final p = await gen.generate('easy', 555) as SudokuPuzzle;
      for (var i = 0; i < 81; i++) {
        expect(
          p.givens[i] == 0,
          p.givens[80 - i] == 0,
          reason: 'cell $i and its 180 degree partner should match',
        );
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(File('assets/manifests/sudoku.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, SudokuGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped level has exactly one solution and needs no guessing',
        () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final puzzle = await gen.generate(tier.id, seed) as SudokuPuzzle;

          expect(
            SudokuSolver.countSolutions(puzzle.givens),
            1,
            reason: '${tier.id} level ${level + 1} (seed $seed)',
          );

          final rating = SudokuSolver.rate(puzzle.givens);
          expect(
            rating,
            isNotNull,
            reason: '${tier.id} level ${level + 1} needs guessing',
          );
          expect(
            rating!.score,
            inInclusiveRange(band.$1, band.$2),
            reason: '${tier.id} level ${level + 1} is filed in the wrong tier',
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('difficulty rises monotonically across the tiers', () async {
      final medians = <int>[];
      for (final tier in gen.tiers) {
        final scores = <int>[];
        for (var level = 0; level < tier.levelCount; level += 6) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as SudokuPuzzle;
          scores.add(SudokuSolver.rate(p.givens)!.score);
        }
        scores.sort();
        medians.add(scores[scores.length ~/ 2]);
      }
      for (var i = 1; i < medians.length; i++) {
        expect(medians[i], greaterThan(medians[i - 1]));
      }
    });
  });

  group('module', () {
    final module = SudokuModule();

    test('the retired highlight-duplicates setting is gone', () {
      final keys = module.settings.map((s) => s.key).toList();
      expect(keys, isNot(contains('highlight_duplicates')),
          reason: 'red-means-wrong made it an invisible no-op; it was retired');
      expect(keys, containsAll(<String>[
        'tile_size',
        'highlight_same_digit',
        'show_pencil_marks',
        'auto_remove_candidates',
      ]));
      // Every remaining setting has a reader — the standing audit question.
      // (tile_size is read by the board to scale the digits.)
      expect(keys.length, 4);
    });

    Future<GameSession> session(String tier, int seed) async => module
        .createSession(
          puzzle: await module.generate(tier, seed),
          tier: tier,
          levelIndex: 0,
          seed: seed,
          sessionId: 's1',
        );

    test('round-trips board state, pencil marks included', () async {
      final s = await session('medium', 8080);
      final state = s.boardState as SudokuState;
      final empty = state.values.indexOf(0);
      state.values[empty] = 5;
      state.pencil[empty] = bitOf(3) | bitOf(7);
      state.selected = empty;
      state.pencilMode = true;

      final restored = module.deserialize(
        s.identityJson(module.serialize(s)),
      );
      final r = restored.boardState as SudokuState;

      expect(r.givens, state.givens);
      expect(r.solution, state.solution);
      expect(r.values, state.values);
      expect(r.pencil, state.pencil);
      expect(r.selected, empty);
      expect(r.pencilMode, isTrue);
    });

    test('detects duplicate entries for the highlight setting', () async {
      final s = await session('easy', 4321);
      final state = s.boardState as SudokuState;
      expect(state.conflicts(), isEmpty);

      // Put the same digit twice in one row.
      final row = [for (var c = 0; c < 9; c++) c];
      final blanks = row.where((i) => state.values[i] == 0).toList();
      expect(blanks.length, greaterThanOrEqualTo(2));
      state.values[blanks[0]] = 4;
      state.values[blanks[1]] = 4;
      expect(state.conflicts(), containsAll([blanks[0], blanks[1]]));
    });

    test('isSolved only when the board matches the solution', () async {
      final s = await session('easy', 1111);
      final state = s.boardState as SudokuState;
      expect(state.isSolved, isFalse);
      state.values.setAll(0, state.solution);
      expect(state.isSolved, isTrue);
    });
  });
}
