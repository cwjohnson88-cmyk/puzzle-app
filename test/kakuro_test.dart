import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/kakuro/kakuro_generator.dart';
import 'package:puzzle_app/games/kakuro/kakuro_module.dart';
import 'package:puzzle_app/games/kakuro/kakuro_solver.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';

void main() {
  final gen = KakuroGenerator();

  group('combinations', () {
    test('a two-cell run summing to three is only 1+2', () {
      final combos = Combos.forRun(2, 3);
      expect(combos.length, 1);
      expect(combos.single, (1 << 0) | (1 << 1));
    });

    test('a two-cell run summing to seventeen is only 8+9', () {
      final combos = Combos.forRun(2, 17);
      expect(combos.length, 1);
      expect(combos.single, (1 << 7) | (1 << 8));
    });

    test('impossible sums have no combinations', () {
      expect(Combos.forRun(2, 1), isEmpty);
      expect(Combos.forRun(2, 18), isEmpty);
      expect(Combos.forRun(9, 44), isEmpty);
    });

    test('all nine digits sum to forty-five, exactly one way', () {
      expect(Combos.forRun(9, 45).length, 1);
    });

    test('never repeats a digit within a combination', () {
      for (var len = 2; len <= 5; len++) {
        for (var sum = 3; sum <= 40; sum++) {
          for (final combo in Combos.forRun(len, sum)) {
            expect(KakuroSolver.popcount(combo), len);
          }
        }
      }
    });
  });

  group('solver', () {
    // Two across runs summing 3 and 4, two down runs summing 4 and 3.
    // The only fit is 1 2 / 3 1.
    final runs = <Run>[
      Run([0, 1], 3),
      Run([2, 3], 4),
      Run([0, 2], 4),
      Run([1, 3], 3),
    ];
    final runsOfCell = [
      [0, 2],
      [0, 3],
      [1, 2],
      [1, 3],
    ];

    test('propagation alone solves a forced grid', () {
      final into = List<int>.filled(4, 0);
      final rating =
          KakuroSolver.propagate(4, runs, runsOfCell, into: into);
      expect(rating, isNotNull);
      expect(rating!.logical, isTrue);
      expect(into, [1, 2, 3, 1]);
    });

    test('and the exhaustive counter agrees it is unique', () {
      expect(KakuroSolver.countSolutions(4, runs, runsOfCell), 1);
    });

    test('an impossible grid is reported, not guessed at', () {
      final bad = <Run>[
        Run([0, 1], 3),
        Run([0, 1], 17),
      ];
      expect(
        KakuroSolver.propagate(2, bad, [
          [0, 1],
          [0, 1],
        ]),
        isNull,
      );
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('medium', 6161) as KakuroPuzzle;
      final b = await gen.generate('medium', 6161) as KakuroPuzzle;
      expect(a.black, b.black);
      expect(a.solution, b.solution);
      expect(a.rightSum, b.rightSum);
    });

    test('every white cell sits in an across run and a down run', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 3141) as KakuroPuzzle;
        final parts = KakuroLayout.forPuzzle(p);
        for (final runs in parts.runsOfCell) {
          expect(runs.length, 2, reason: '${tier.id}: every cell needs both');
        }
      }
    });

    test('declared sums match the intended solution', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 2718) as KakuroPuzzle;
        final parts = KakuroLayout.forPuzzle(p);
        for (final run in parts.runs) {
          final digits = [
            for (final c in run.cells) p.solution[parts.whiteCells[c]],
          ];
          expect(digits.fold<int>(0, (a, b) => a + b), run.sum);
          expect(digits.toSet().length, digits.length,
              reason: 'no repeats within a run');
          expect(digits.every((d) => d >= 1 && d <= 9), isTrue);
        }
      }
    });

    test('grid size matches the tier', () async {
      const expected = {'easy': 7, 'medium': 9, 'hard': 11};
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 1234) as KakuroPuzzle;
        expect(p.size, expected[tier.id]);
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(File('assets/manifests/kakuro.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, KakuroGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped level has exactly one solution, confirmed twice',
        () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as KakuroPuzzle;
          final parts = KakuroLayout.forPuzzle(p);
          final where = '${tier.id} level ${level + 1} (seed $seed)';

          // Propagation completing is the fast proof of uniqueness...
          final deduced = List<int>.filled(parts.whiteCells.length, 0);
          final rating = KakuroSolver.propagate(
            parts.whiteCells.length,
            parts.runs,
            parts.runsOfCell,
            into: deduced,
          );
          expect(rating?.logical, isTrue, reason: '$where needs guessing');
          for (var i = 0; i < parts.whiteCells.length; i++) {
            expect(deduced[i], p.solution[parts.whiteCells[i]], reason: where);
          }

          // ...and the exhaustive counter is the independent second opinion,
          // so a bug in propagation cannot quietly pass a bad level.
          expect(
            KakuroSolver.countSolutions(
              parts.whiteCells.length,
              parts.runs,
              parts.runsOfCell,
            ),
            1,
            reason: '$where is not uniquely solvable',
          );

          final result = await gen.validate(p);
          expect(result.uniqueSolution, isTrue, reason: where);
          expect(result.difficultyScore, inInclusiveRange(band.$1, band.$2),
              reason: '$where is filed in the wrong tier');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 6)));
  });

  group('module', () {
    final module = KakuroModule();

    Future<GameSession> session(String tier, int seed) async =>
        module.createSession(
          puzzle: await module.generate(tier, seed),
          tier: tier,
          levelIndex: 0,
          seed: seed,
          sessionId: 's1',
        );

    test('round-trips board state', () async {
      final s = await session('easy', 4242);
      final state = s.boardState as KakuroState;
      final white = state.black.indexOf(false);
      state.values[white] = 5;
      state.pencil[white] = KakuroSolver.bitOf(3);
      state.selected = white;
      state.pencilMode = true;

      final restored =
          module.deserialize(s.identityJson(module.serialize(s)));
      final r = restored.boardState as KakuroState;
      expect(r.size, state.size);
      expect(r.black, state.black);
      expect(r.solution, state.solution);
      expect(r.rightSum, state.rightSum);
      expect(r.values, state.values);
      expect(r.pencil, state.pencil);
      expect(r.selected, white);
      expect(r.pencilMode, isTrue);
    });

    test('candidate filtering never rules out the correct digit', () async {
      for (final tier in module.tiers) {
        final s = await session(tier.id, 909);
        final state = s.boardState as KakuroState;
        for (var i = 0; i < state.values.length; i++) {
          if (state.black[i]) continue;
          final allowed = KakuroModule.candidatesFor(state, i);
          expect(
            allowed & KakuroSolver.bitOf(state.solution[i]),
            isNot(0),
            reason: '${tier.id} cell $i excluded its own answer',
          );
        }
      }
    });

    test('the candidate mask does not depend on the cell\'s own value',
        () async {
      // Selecting a cell that already holds a digit used to compute the mask
      // for the run's OTHER blank: it folded the selected cell's own value into
      // the "used" set and greyed out every digit that could replace it. What
      // can go in a cell must not depend on what is already sitting in it.
      for (final tier in module.tiers) {
        final s = await session(tier.id, 4321);
        final state = s.boardState as KakuroState;
        for (var i = 0; i < state.values.length; i++) {
          if (state.black[i]) continue;
          final whenEmpty = KakuroModule.candidatesFor(state, i);
          if (whenEmpty == 0) continue;
          var d = 1;
          while (whenEmpty & KakuroSolver.bitOf(d) == 0) {
            d++;
          }
          state.values[i] = d;
          final whenFilled = KakuroModule.candidatesFor(state, i);
          state.values[i] = 0;
          expect(whenFilled, whenEmpty,
              reason: '${tier.id} cell $i: mask changed once the cell held $d');
        }
      }
    });

    test('a hint fills a correct cell', () async {
      final s = await session('easy', 555);
      final state = s.boardState as KakuroState;
      expect(module.applyHint(s), isNotNull);
      final filled = [
        for (var i = 0; i < state.values.length; i++)
          if (!state.black[i] && state.values[i] != 0) i,
      ];
      expect(filled.length, 1);
      expect(state.values[filled.single], state.solution[filled.single]);
    });

    test('a hint clears a wrong entry before revealing anything', () async {
      final s = await session('easy', 606);
      final state = s.boardState as KakuroState;
      final white = state.black.indexOf(false);
      final wrong = state.solution[white] == 9 ? 8 : 9;
      state.values[white] = wrong;

      final result = module.applyHint(s);
      expect(result!.description, contains('Removed an incorrect entry'));
      expect(state.values[white], 0);
    });

    test('a solved board offers no hint', () async {
      final s = await session('easy', 707);
      final state = s.boardState as KakuroState;
      for (var i = 0; i < state.values.length; i++) {
        if (!state.black[i]) state.values[i] = state.solution[i];
      }
      expect(state.isSolved, isTrue);
      expect(module.applyHint(s), isNull);
    });
  });
}
