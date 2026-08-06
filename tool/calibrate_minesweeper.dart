/// Measured no-guess rate and difficulty spread per tier.
///   dart run tool/calibrate_minesweeper.dart [samplesPerTier]
library;

import 'dart:io';

import 'package:puzzle_app/games/minesweeper/minesweeper_generator.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main(List<String> args) async {
  stdout.writeln('');
  final samples = args.isEmpty ? 15 : int.parse(args.first);
  final gen = MinesweeperGenerator();

  for (final tier in gen.tiers) {
    final scores = <int>[];
    final rejects = <String, int>{};
    final prng = Prng.stream(0xCA11B, gen.generatorVersion, tier.id);
    final started = DateTime.now();

    for (var n = 0; n < samples; n++) {
      final p = await gen.generate(tier.id, prng.nextUint32());
      final r = await gen.validate(p);
      if (!r.uniqueSolution) {
        rejects[r.hardestTechnique] = (rejects[r.hardestTechnique] ?? 0) + 1;
        continue;
      }
      scores.add(r.difficultyScore);
    }

    final ms = DateTime.now().difference(started).inMilliseconds / samples;
    scores.sort();
    stdout.writeln('== ${tier.id}  (${ms.toStringAsFixed(0)}ms each)');
    if (scores.isEmpty) {
      stdout.writeln('   ALL $samples REJECTED $rejects');
      continue;
    }
    stdout.writeln('   accepted ${scores.length}/$samples  '
        'min ${scores.first}  p50 ${scores[scores.length ~/ 2]}  '
        'max ${scores.last}   rejected $rejects');
  }
}
