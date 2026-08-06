/// Prints the measured difficulty distribution and rejection rate per tier, so
/// the bands in WordSearchGenerator are set from observation.
///
///   dart run tool/calibrate_wordsearch.dart [samplesPerTier]
library;

import 'dart:io';

import 'package:puzzle_app/games/wordsearch/wordsearch_generator.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main(List<String> args) async {
  final samples = args.isEmpty ? 60 : int.parse(args.first);
  final gen = WordSearchGenerator(
    loadBank: () async => WordBank.parse(
      await File('assets/wordlist/words.txt').readAsString(),
      await File('assets/wordlist/blocklist.txt').readAsString(),
    ),
  );

  for (final tier in gen.tiers) {
    final scores = <int>[];
    final rejects = <String, int>{};
    final prng = Prng.stream(0xCA11B, gen.generatorVersion, tier.id);
    final started = DateTime.now();

    for (var n = 0; n < samples; n++) {
      final puzzle = await gen.generate(tier.id, prng.nextUint32());
      final result = await gen.validate(puzzle);
      if (!result.uniqueSolution) {
        final key = result.hardestTechnique.contains('blocked')
            ? 'blocked word'
            : result.hardestTechnique.contains('appears')
                ? 'duplicate run'
                : result.hardestTechnique;
        rejects[key] = (rejects[key] ?? 0) + 1;
        continue;
      }
      scores.add(result.difficultyScore);
    }

    final elapsed = DateTime.now().difference(started);
    scores.sort();
    stdout.writeln('== ${tier.id}  ($samples samples, '
        '${(elapsed.inMilliseconds / samples).toStringAsFixed(1)}ms each)');
    if (scores.isEmpty) {
      stdout.writeln('   ALL REJECTED $rejects');
      continue;
    }
    stdout.writeln('   accepted ${scores.length}/$samples   '
        'min ${scores.first}  p10 ${_p(scores, .1)}  p50 ${_p(scores, .5)}  '
        'p90 ${_p(scores, .9)}  max ${scores.last}');
    stdout.writeln('   rejected $rejects');
  }
}

int _p(List<int> s, double q) => s[(q * (s.length - 1)).round()];
