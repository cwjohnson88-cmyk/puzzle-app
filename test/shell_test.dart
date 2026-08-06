import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/tapcount/tapcount_generator.dart';
import 'package:puzzle_app/games/tapcount/tapcount_module.dart';
import 'package:puzzle_app/shell/progression/ladder.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/scoring/run_record.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/util/prng.dart';

/// Phase 1 checks that need no database. The stateful half (save, resume,
/// unlock, version discard) is exercised against the real database in
/// db_test.dart.
void main() {
  group('Prng', () {
    test('is deterministic for a given seed', () {
      final a = List.generate(20, (_) => Prng(1234).nextUint32());
      final b = Prng(1234);
      expect(a.first, b.nextUint32());

      final first = List.generate(50, (_) => Prng.stream(99, 1, 'easy').nextUint32());
      expect(first.toSet().length, 1, reason: 'same seed, same first value');
    });

    test('produces the same sequence from the same stream', () {
      final a = Prng.stream(4242, 3, 'hard');
      final b = Prng.stream(4242, 3, 'hard');
      for (var i = 0; i < 100; i++) {
        expect(a.nextUint32(), b.nextUint32());
      }
    });

    test('different salts decorrelate', () {
      final a = Prng.stream(4242, 3, 'easy');
      final b = Prng.stream(4242, 3, 'hard');
      final collisions = List.generate(50, (_) => a.nextUint32() == b.nextUint32())
          .where((x) => x)
          .length;
      expect(collisions, lessThan(3));
    });

    test('stays inside 32 bits, so native and web agree', () {
      final p = Prng(7);
      for (var i = 0; i < 1000; i++) {
        final v = p.nextUint32();
        expect(v, greaterThanOrEqualTo(0));
        expect(v, lessThan(0x100000000));
      }
    });

    test('nextInt is unbiased enough and never out of range', () {
      final p = Prng(11);
      final counts = List.filled(6, 0);
      for (var i = 0; i < 60000; i++) {
        final v = p.nextInt(6);
        expect(v, inInclusiveRange(0, 5));
        counts[v]++;
      }
      for (final c in counts) {
        expect(c, greaterThan(9000));
        expect(c, lessThan(11000));
      }
    });
  });

  group('TapCount generator', () {
    final gen = TapCountGenerator();

    test('same seed produces the identical puzzle', () async {
      final a = await gen.generate('medium', 987654) as TapPuzzle;
      final b = await gen.generate('medium', 987654) as TapPuzzle;
      expect(a.target, b.target);
      expect(a.decoyOnLeft, b.decoyOnLeft);
    });

    test('a generator version bump changes the puzzle', () async {
      // Same seed, different stream salt: this is what makes §3.3 necessary.
      final v1 = Prng.stream(987654, 1, 'medium').nextUint32();
      final v2 = Prng.stream(987654, 2, 'medium').nextUint32();
      expect(v1, isNot(v2));
    });

    test('every generated puzzle lands in its tier band', () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var seed = 1; seed < 200; seed++) {
          final puzzle = await gen.generate(tier.id, seed);
          final result = await gen.validate(puzzle);
          expect(result.uniqueSolution, isTrue);
          expect(result.difficultyScore, inInclusiveRange(band.$1, band.$2));
        }
      }
    });
  });

  group('unlock rules', () {
    TierProgress p(int completed, int skipped) => TierProgress(
          tier: 'easy',
          levelCount: 10,
          completed: completed,
          skipped: skipped,
        );

    test('60% weighted opens the next tier', () {
      expect(UnlockRules.tierUnlockedBy(p(6, 0)), isTrue);
      expect(UnlockRules.tierUnlockedBy(p(5, 0)), isFalse);
    });

    test('skips count at half weight', () {
      // 4 completed + 4 skipped = 6.0/10 weighted, 40% completed.
      expect(UnlockRules.tierUnlockedBy(p(4, 4)), isTrue);
    });

    test('the 30% completed floor stops pure skipping', () {
      // 2 completed + 8 skipped = 6.0/10 weighted but only 20% completed.
      expect(UnlockRules.tierUnlockedBy(p(2, 8)), isFalse);
      expect(UnlockRules.tierUnlockedBy(p(3, 6)), isTrue);
    });

    test('the 0.1 dead end is gone', () {
      // A heavy skipper who reached the end of the tier used to sit at 40%
      // with nowhere to go. Now they are through.
      expect(UnlockRules.tierUnlockedBy(p(4, 6)), isTrue);
    });
  });

  group('stars', () {
    RunRecord run({
      int mistakes = 0,
      int hints = 0,
      Duration elapsed = const Duration(seconds: 10),
      bool skipped = false,
    }) =>
        RunRecord(
          id: 'r',
          gameId: 'tapcount',
          tier: 'easy',
          levelIndex: 0,
          generatorVersion: 1,
          elapsed: elapsed,
          mistakes: mistakes,
          hintsUsed: hints,
          skipped: skipped,
          completedAt: DateTime(2026),
        );

    const par = Duration(seconds: 15);

    test('clean run under par is three stars', () {
      expect(defaultStarsFor(run(), par), 3);
    });

    test('over par loses the third star', () {
      expect(defaultStarsFor(run(elapsed: const Duration(seconds: 20)), par), 2);
    });

    test('a hint suppresses three stars', () {
      expect(defaultStarsFor(run(hints: 1), par), 2);
    });

    test('a skip scores zero', () {
      expect(defaultStarsFor(run(skipped: true), par), 0);
    });

    test('one star needs both thresholds broken, as §5 words it', () {
      expect(defaultStarsFor(run(mistakes: 9, hints: 3), par), 1);
      expect(defaultStarsFor(run(mistakes: 9, hints: 0), par), 2);
    });
  });

  group('seed manifest', () {
    final module = TapCountModule();

    SeedManifestLoader loaderFor(String json) =>
        SeedManifestLoader(readAsset: (_) async => json);

    String manifestJson({int version = TapCountGenerator.version, int count = 5}) =>
        jsonEncode({
          'gameId': 'tapcount',
          'generatorVersion': version,
          'tiers': {
            for (final t in module.tiers)
              t.id: {
                'par_ms': 1000,
                'seeds': List.generate(count, (i) => i + 1),
              },
          },
        });

    test('loads and indexes seeds by level', () async {
      final m = await loaderFor(manifestJson()).load(module);
      expect(m.seedFor('easy', 0), 1);
      expect(m.seedFor('hard', 4), 5);
    });

    test('refuses a manifest built for another generator version', () async {
      expect(
        () => loaderFor(manifestJson(version: 99)).load(module),
        throwsA(isA<ManifestException>()),
      );
    });

    test('refuses a manifest with fewer seeds than declared levels', () async {
      expect(
        () => loaderFor(manifestJson(count: 2)).load(module),
        throwsA(isA<ManifestException>()),
      );
    });

    test('refuses a missing asset with an actionable message', () async {
      final loader = SeedManifestLoader(readAsset: (_) => throw 'nope');
      expect(
        () => loader.load(module),
        throwsA(isA<ManifestException>().having(
          (e) => e.message,
          'message',
          contains('build_manifests'),
        )),
      );
    });
  });

  group('session serialization', () {
    test('round-trips through the module contract', () async {
      final module = TapCountModule();
      final puzzle = await module.generate('hard', 4242);
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'hard',
        levelIndex: 3,
        seed: 4242,
        sessionId: 's1',
      );
      (session.boardState as TapState).taps = 4;
      session.recordMistake();
      session.elapsed = const Duration(seconds: 42);

      final board = module.serialize(session);
      final restored = module.deserialize(session.identityJson(board));

      expect(restored.sessionId, 's1');
      expect(restored.tier, 'hard');
      expect(restored.levelIndex, 3);
      expect(restored.seed, 4242);
      expect(restored.mistakes, 1);
      expect(restored.elapsed, const Duration(seconds: 42));
      expect((restored.boardState as TapState).taps, 4);
      expect(
        (restored.boardState as TapState).target,
        (session.boardState as TapState).target,
      );
    });
  });

  group('hints', () {
    test('a hint that reveals nothing returns null', () async {
      final module = TapCountModule();
      final puzzle = await module.generate('easy', 5) as TapPuzzle;
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'easy',
        levelIndex: 0,
        seed: 5,
        sessionId: 's',
      );
      (session.boardState as TapState).taps = puzzle.target;
      expect(module.applyHint(session), isNull);
    });

    test('a useful hint advances the board', () async {
      final module = TapCountModule();
      final puzzle = await module.generate('easy', 5) as TapPuzzle;
      final session = module.createSession(
        puzzle: puzzle,
        tier: 'easy',
        levelIndex: 0,
        seed: 5,
        sessionId: 's',
      );
      expect(module.applyHint(session), isNotNull);
      expect((session.boardState as TapState).taps, 1);
    });
  });
}
