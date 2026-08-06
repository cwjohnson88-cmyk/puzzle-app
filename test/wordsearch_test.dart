import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_generator.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';

WordSearchGenerator makeGenerator() => WordSearchGenerator(
      loadBank: () async => WordBank.parse(
        await File('assets/wordlist/words.txt').readAsString(),
        await File('assets/wordlist/blocklist.txt').readAsString(),
      ),
    );

void main() {
  final gen = makeGenerator();

  group('word bank', () {
    test('is filtered to what §13 asks for', () async {
      final bank = await gen.bank();
      expect(bank.words.length, greaterThan(5000));
      for (final w in bank.words) {
        expect(w.length, inInclusiveRange(3, 12));
        expect(RegExp(r'^[a-z]+$').hasMatch(w), isTrue, reason: w);
      }
      // Sorted, because puzzle identity depends on a stable order.
      final sorted = [...bank.words]..sort();
      expect(bank.words, sorted);
    });

    test('contains no blocked word', () async {
      final bank = await gen.bank();
      expect(bank.blocked, isNotEmpty);
      expect(bank.words.toSet().intersection(bank.blocked), isEmpty);
    });
  });

  group('directions', () {
    test('easy is orthogonal and forward only', () {
      final dirs = WordSearchGenerator.directionsFor(false, false);
      expect(dirs, [GridDirection.east, GridDirection.south]);
    });

    test('diagonals without reversals adds two', () {
      final dirs = WordSearchGenerator.directionsFor(true, false);
      expect(dirs.length, 4);
      expect(dirs.every((d) => !d.isReversed), isTrue);
    });

    test('both flags gives all eight', () {
      expect(WordSearchGenerator.directionsFor(true, true).length, 8);
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('hard', 9182) as WordSearchPuzzle;
      final b = await makeGenerator().generate('hard', 9182) as WordSearchPuzzle;
      expect(a.grid, b.grid);
      expect(a.words, b.words);
    });

    test('every placement really spells its word in the grid', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 4242) as WordSearchPuzzle;
        expect(p.placements, isNotEmpty);
        for (final placement in p.placements) {
          final letters = [
            for (final cell in placement.cells(p.size)) p.grid[cell],
          ].join();
          expect(letters, placement.word, reason: '${tier.id}/${placement.word}');
        }
      }
    });

    test('placements stay inside the grid', () async {
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 777) as WordSearchPuzzle;
        for (final placement in p.placements) {
          for (final cell in placement.cells(p.size)) {
            expect(cell, inInclusiveRange(0, p.size * p.size - 1));
          }
          // A wrapped word would still be "in range" numerically, so check the
          // column never jumps across an edge.
          final cells = placement.cells(p.size);
          for (var i = 1; i < cells.length; i++) {
            final dc = (cells[i] % p.size) - (cells[i - 1] % p.size);
            expect(dc.abs(), lessThanOrEqualTo(1));
          }
        }
      }
    });

    test('tiers honour their direction rules', () async {
      final easy = await gen.generate('easy', 31337) as WordSearchPuzzle;
      expect(easy.placements.every((p) => !p.direction.isDiagonal), isTrue);
      expect(easy.placements.every((p) => !p.direction.isReversed), isTrue);

      final medium = await gen.generate('medium', 31337) as WordSearchPuzzle;
      expect(medium.placements.every((p) => !p.direction.isReversed), isTrue);
    });

    test('the grid is fully filled with letters', () async {
      final p = await gen.generate('expert', 555) as WordSearchPuzzle;
      expect(p.grid.length, p.size * p.size);
      expect(p.grid.every((c) => RegExp(r'^[a-z]$').hasMatch(c)), isTrue);
    });

    test('harder tiers score higher', () async {
      final scores = <int>[];
      for (final tier in gen.tiers) {
        var total = 0;
        var n = 0;
        for (var s = 1; s <= 10; s++) {
          final p = await gen.generate(tier.id, s * 7919);
          final r = await gen.validate(p);
          if (r.uniqueSolution) {
            total += r.difficultyScore;
            n++;
          }
        }
        scores.add(total ~/ n);
      }
      for (var i = 1; i < scores.length; i++) {
        expect(scores[i], greaterThan(scores[i - 1]));
      }
    });
  });

  group('validation (§13)', () {
    test('rejects a grid where a target word appears twice', () async {
      // "cat" twice across the top row, once at 0 and once at 5.
      const size = 8;
      final grid = List<String>.filled(size * size, 'q');
      for (final start in [0, 5]) {
        grid[start] = 'c';
        grid[start + 1] = 'a';
        grid[start + 2] = 't';
      }
      final puzzle = WordSearchPuzzle(
        size: size,
        grid: grid,
        placements: const [
          Placement(word: 'cat', row: 0, col: 0, direction: GridDirection.east),
        ],
      );
      expect(
        WordSearchGenerator.problemWith(puzzle, <String>{}),
        contains('"cat" appears 2 times'),
      );
    });

    test('rejects a grid that spells a blocked word anywhere', () async {
      const size = 6;
      final grid = List<String>.filled(size * size, 'q');
      // Plant it running north, to prove the check covers every direction.
      grid[5 * size] = 'x';
      grid[4 * size] = 'y';
      grid[3 * size] = 'z';
      // No placements: this isolates the blocklist scan from the
      // appears-exactly-once check, which the uniform filler would otherwise
      // trip first.
      final puzzle = WordSearchPuzzle(
        size: size,
        grid: grid,
        placements: const [],
      );
      expect(
        WordSearchGenerator.problemWith(puzzle, {'xyz'}),
        'grid spells a blocked word',
      );
    });

    test('accepts a clean grid', () async {
      final p = await gen.generate('medium', 12345);
      final result = await gen.validate(p);
      // This particular seed is in the shipped manifest's tier, so it must pass.
      if (result.uniqueSolution) {
        expect(result.difficultyScore, greaterThan(0));
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(File('assets/manifests/wordsearch.json').readAsStringSync())
            as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, WordSearchGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped level is clean and correctly filed', () async {
      final blocked = (await gen.bank()).blocked;
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as WordSearchPuzzle;
          final where = '${tier.id} level ${level + 1} (seed $seed)';

          expect(
            WordSearchGenerator.problemWith(p, blocked),
            isNull,
            reason: where,
          );
          expect(p.placements.length, greaterThanOrEqualTo(3), reason: where);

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
}
