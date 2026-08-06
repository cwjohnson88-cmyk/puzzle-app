/// Measured score spread per tier.
///   dart run tool/calibrate_cryptogram.dart
library;

import 'dart:io';

import 'package:puzzle_app/games/cryptogram/cryptogram_generator.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main() async {
  stdout.writeln('');
  final gen = CryptogramGenerator(
    loadCorpus: () =>
        File('assets/cryptogram_texts/texts.json').readAsString(),
  );
  final corpus = await gen.corpus();

  for (final tier in gen.tiers) {
    final pool = corpus.byTier[tier.id]!;
    final lengths = pool.map((t) => t.text.length).toList()..sort();
    final scores = <int>[];
    final prng = Prng.stream(7, gen.generatorVersion, tier.id);
    for (var n = 0; n < 60; n++) {
      final p = await gen.generate(tier.id, prng.nextUint32());
      final r = await gen.validate(p);
      if (r.uniqueSolution) scores.add(r.difficultyScore);
    }
    scores.sort();
    stdout.writeln('== ${tier.id}  texts=${pool.length}  '
        'len ${lengths.first}-${lengths.last}  '
        'clues=${CryptogramGenerator.cluesFor[tier.id]}');
    stdout.writeln('   score ${scores.first} .. ${scores.last}');
  }
}
