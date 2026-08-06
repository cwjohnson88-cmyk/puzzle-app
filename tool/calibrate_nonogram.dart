/// Measured difficulty distribution per tier. See CLAUDE.md.
///   dart run tool/calibrate_nonogram.dart [samplesPerTier]
library;

import 'dart:io';

import 'package:puzzle_app/games/nonogram/nonogram_generator.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main(List<String> args) async {
  final samples = args.isEmpty ? 40 : int.parse(args.first);
  final gen = NonogramGenerator();

  for (final tier in gen.tiers) {
    final scores = <int>[];
    final prng = Prng.stream(0xCA11B, gen.generatorVersion, tier.id);
    final started = DateTime.now();

    for (var n = 0; n < samples; n++) {
      final p = await gen.generate(tier.id, prng.nextUint32());
      final r = await gen.validate(p);
      if (!r.uniqueSolution) continue;
      scores.add(r.difficultyScore);
    }

    final ms = DateTime.now().difference(started).inMilliseconds / samples;
    scores.sort();
    stdout.writeln('== ${tier.id}  (${ms.toStringAsFixed(1)}ms each)');
    if (scores.isEmpty) {
      stdout.writeln('   ALL $samples REJECTED');
      continue;
    }
    stdout.writeln('   accepted ${scores.length}/$samples   '
        'min ${scores.first}  p10 ${_p(scores, .1)}  p50 ${_p(scores, .5)}  '
        'p90 ${_p(scores, .9)}  max ${scores.last}');
  }
}

int _p(List<int> s, double q) => s[(q * (s.length - 1)).round()];
