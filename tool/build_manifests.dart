/// Offline seed search and verification (§13).
///
/// Pure Dart, no Flutter: run it with `dart run tool/build_manifests.dart`.
/// It imports each game's generator directly, runs generation and validation
/// on the host, and writes `assets/manifests/<gameId>.json`.
///
/// Every level a player can reach must have been confirmed to have exactly one
/// solution. That check cannot happen on device — a puzzle with two valid
/// answers is silent, and nobody catches it in manual testing — so it happens
/// here, where the seeds are chosen.
///
/// Usage:
///   dart run tool/build_manifests.dart            # write manifests
///   dart run tool/build_manifests.dart --verify   # CI: check, never write
///   dart run tool/build_manifests.dart --game sudoku
library;

import 'dart:convert';
import 'dart:io';

import 'package:puzzle_app/games/cryptogram/cryptogram_generator.dart';
import 'package:puzzle_app/games/kakuro/kakuro_generator.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_generator.dart';
import 'package:puzzle_app/games/nonogram/nonogram_generator.dart';
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_generator.dart';
import 'package:puzzle_app/shell/progression/generator.dart';
import 'package:puzzle_app/shell/progression/ladder.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/util/prng.dart';

/// Every ladder game's generator. Add one line per game as they land.
final List<PuzzleGenerator> generators = [
  SudokuGenerator(),
  NonogramGenerator(),
  KakuroGenerator(),
  MinesweeperGenerator(),
  cryptogramGenerator(),
  wordSearchGenerator(),
];

/// Word Search needs its bundled content asset; the tool reads it off disk
/// while the app reads it through rootBundle.
WordSearchGenerator wordSearchGenerator() => WordSearchGenerator(
      loadBank: () async => WordBank.parse(
        await File('assets/wordlist/words.txt').readAsString(),
        await File('assets/wordlist/blocklist.txt').readAsString(),
      ),
    );

/// Cryptogram reads its verified corpus off disk here; the app uses rootBundle.
CryptogramGenerator cryptogramGenerator() => CryptogramGenerator(
      loadCorpus: () =>
          File('assets/cryptogram_texts/texts.json').readAsString(),
    );

/// Where the seed search starts. Fixed, so a rebuild of an unchanged generator
/// produces a byte-identical manifest — §13 requires manifests be checked in
/// and not regenerated non-deterministically.
const int searchRoot = 0x5EED;

/// Give up rather than spin forever if a generator cannot fill a tier.
const int maxCandidatesPerTier = 200000;

Future<int> main(List<String> args) async {
  final verify = args.contains('--verify');
  final gameArg = _valueOf(args, '--game');

  final selected = gameArg == null
      ? generators
      : generators.where((g) => g.gameId == gameArg).toList();

  if (selected.isEmpty) {
    stderr.writeln('No generator matches --game $gameArg');
    return 2;
  }

  var failures = 0;
  for (final generator in selected) {
    failures += await _process(generator, verify: verify);
  }

  if (failures > 0) {
    stderr.writeln('\n$failures problem(s). Build should fail.');
    exitCode = 1;
    return 1;
  }
  stdout.writeln('\nAll manifests OK.');
  return 0;
}

String? _valueOf(List<String> args, String flag) {
  final i = args.indexOf(flag);
  return (i >= 0 && i + 1 < args.length) ? args[i + 1] : null;
}

Future<int> _process(PuzzleGenerator generator, {required bool verify}) async {
  final path = 'assets/manifests/${generator.gameId}.json';
  stdout.writeln('== ${generator.gameId} (generatorVersion '
      '${generator.generatorVersion})');

  if (verify) return _verify(generator, path);

  final started = DateTime.now();
  final search = await _search(generator);
  if (search == null) return 1;

  final manifest = SeedManifest(
    gameId: generator.gameId,
    generatorVersion: generator.generatorVersion,
    tiers: {
      for (final tier in generator.tiers)
        tier.id: TierSeeds(
          par: generator.par(tier.id),
          seeds: search[tier.id]!,
        ),
    },
  );

  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(manifest.toJson())}\n',
  );

  final elapsed = DateTime.now().difference(started);
  stdout.writeln('   wrote $path in ${elapsed.inMilliseconds}ms');
  return 0;
}

/// Walks candidate seeds and keeps only those that have a unique solution AND
/// whose MEASURED difficulty falls in the band of the tier they were generated
/// for. Anything else is discarded.
///
/// A seed cannot be re-filed under a different tier than the one that produced
/// it. `generate(tier, seed)` is tier-dependent — the tier salts the PRNG
/// stream and selects the generation parameters — so the same seed under
/// another tier is a completely different puzzle with a different difficulty.
/// Cross-filing wrote seeds whose rating belonged to a puzzle that no longer
/// existed once the level was replayed; `--verify` caught it.
///
/// The band check still does §13's real work: it rejects a puzzle whose
/// measured difficulty disagrees with the tier whose parameters produced it,
/// rather than hoping those parameters correlate with hardness.
Future<Map<TierId, List<int>>?> _search(PuzzleGenerator generator) async {
  final wanted = {for (final t in generator.tiers) t.id: t.levelCount};
  final found = {for (final t in generator.tiers) t.id: <int>[]};
  final usedSeeds = <int>{};

  for (final tier in generator.tiers) {
    final prng = Prng.stream(searchRoot, generator.generatorVersion, tier.id);
    var candidates = 0;
    var nonUnique = 0;
    final misfiled = <TierId, int>{};

    while (found[tier.id]!.length < wanted[tier.id]! &&
        candidates < maxCandidatesPerTier) {
      candidates++;
      final seed = prng.nextUint32();
      if (!usedSeeds.add(seed)) continue;

      final puzzle = await generator.generate(tier.id, seed);
      final result = await generator.validate(puzzle);

      if (!result.uniqueSolution) {
        nonUnique++;
        continue;
      }

      final home = _binFor(generator, result.difficultyScore);
      if (home != tier.id) {
        final key = home ?? 'out of range';
        misfiled[key] = (misfiled[key] ?? 0) + 1;
        continue;
      }
      found[tier.id]!.add(seed);
    }

    if (found[tier.id]!.length < wanted[tier.id]!) {
      stderr.writeln(
        '   FAIL ${tier.id}: only ${found[tier.id]!.length} of '
        '${wanted[tier.id]} verified seeds after $candidates candidates',
      );
      return null;
    }

    // Log what was thrown away. A tier that only fills by discarding 95% of
    // candidates is a generator that needs retuning, and silence would hide it.
    final rejected = [
      if (nonUnique > 0) '$nonUnique not unique',
      for (final e in misfiled.entries) '${e.value} measured ${e.key}',
    ];
    stdout.writeln(
      '   ${tier.id.padRight(8)} ${found[tier.id]!.length} seeds '
      'from $candidates candidates'
      '${rejected.isEmpty ? '' : '  (rejected: ${rejected.join(', ')})'}',
    );
  }

  return found;
}

TierId? _binFor(PuzzleGenerator generator, int difficultyScore) {
  for (final tier in generator.tiers) {
    final (min, max) = generator.difficultyBandFor(tier.id);
    if (difficultyScore >= min && difficultyScore <= max) return tier.id;
  }
  return null;
}

/// CI mode. Re-validates every shipped seed and fails on any mismatch, so a
/// generator change that was not accompanied by a manifest rebuild cannot ship.
Future<int> _verify(PuzzleGenerator generator, String path) async {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('   FAIL missing $path');
    return 1;
  }

  final manifest = SeedManifest.fromJson(
    jsonDecode(await file.readAsString()) as Map<String, dynamic>,
  );

  var problems = 0;

  if (manifest.generatorVersion != generator.generatorVersion) {
    stderr.writeln(
      '   FAIL manifest is for generatorVersion ${manifest.generatorVersion}, '
      'generator is at ${generator.generatorVersion}',
    );
    problems++;
  }

  for (final tier in generator.tiers) {
    final seeds = manifest.tiers[tier.id]?.seeds ?? const <int>[];
    if (seeds.length < tier.levelCount) {
      stderr.writeln('   FAIL ${tier.id}: ${seeds.length} seeds for '
          '${tier.levelCount} levels');
      problems++;
      continue;
    }

    final declaredPar = manifest.tiers[tier.id]!.par;
    if (declaredPar != generator.par(tier.id)) {
      stderr.writeln('   FAIL ${tier.id}: manifest par ${declaredPar.inMilliseconds}ms '
          '!= generator par ${generator.par(tier.id).inMilliseconds}ms');
      problems++;
    }

    var badLevels = 0;
    for (var i = 0; i < tier.levelCount; i++) {
      final puzzle = await generator.generate(tier.id, seeds[i]);
      final result = await generator.validate(puzzle);
      if (!result.uniqueSolution) {
        stderr.writeln('   FAIL ${tier.id} level ${i + 1} (seed ${seeds[i]}): '
            'not uniquely solvable');
        problems++;
        badLevels++;
        continue;
      }
      final home = _binFor(generator, result.difficultyScore);
      if (home != tier.id) {
        stderr.writeln('   FAIL ${tier.id} level ${i + 1} (seed ${seeds[i]}): '
            'measures as ${home ?? 'out of range'}');
        problems++;
        badLevels++;
      }
    }
    stdout.writeln('   ${tier.id.padRight(8)} '
        '${tier.levelCount - badLevels}/${tier.levelCount} seeds verified');
  }

  return problems;
}
