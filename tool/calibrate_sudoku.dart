/// One-off calibration aid: prints the measured difficulty distribution for
/// each digging configuration, so the bands in SudokuGenerator are set from
/// observed scores rather than guessed at.
///
///   dart run tool/calibrate_sudoku.dart [samplesPerTier]
library;

import 'dart:io';

import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
import 'package:puzzle_app/games/sudoku/sudoku_solver.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main(List<String> args) async {
  final samples = args.isEmpty ? 40 : int.parse(args.first);
  final gen = SudokuGenerator();

  for (final tier in gen.tiers) {
    final scores = <int>[];
    final clues = <int>[];
    final hardest = <String, int>{};
    var unsolvableByLogic = 0;
    var notUnique = 0;

    final prng = Prng.stream(0xCA11B, gen.generatorVersion, tier.id);
    final started = DateTime.now();

    for (var n = 0; n < samples; n++) {
      final seed = prng.nextUint32();
      final puzzle =
          await gen.generate(tier.id, seed) as SudokuPuzzle;
      if (SudokuSolver.countSolutions(puzzle.givens) != 1) {
        notUnique++;
        continue;
      }
      final rating = SudokuSolver.rate(puzzle.givens);
      if (rating == null) {
        unsolvableByLogic++;
        continue;
      }
      scores.add(rating.score);
      clues.add(puzzle.clueCount);
      hardest[rating.hardest.label] = (hardest[rating.hardest.label] ?? 0) + 1;
    }

    final elapsed = DateTime.now().difference(started);
    scores.sort();
    clues.sort();

    stdout.writeln('== ${tier.id}  ($samples samples, '
        '${elapsed.inMilliseconds}ms, '
        '${(elapsed.inMilliseconds / samples).toStringAsFixed(0)}ms each)');
    if (scores.isEmpty) {
      stdout.writeln('   nothing rateable');
      continue;
    }
    stdout.writeln('   score   min ${scores.first}  p10 ${_p(scores, 0.10)}  '
        'p50 ${_p(scores, 0.50)}  p90 ${_p(scores, 0.90)}  max ${scores.last}');
    stdout.writeln('   clues   min ${clues.first}  p50 ${_p(clues, 0.50)}  '
        'max ${clues.last}');
    stdout.writeln('   hardest $hardest');
    stdout.writeln('   rejected: $notUnique not unique, '
        '$unsolvableByLogic need guessing');
  }
}

int _p(List<int> sorted, double q) =>
    sorted[(q * (sorted.length - 1)).round()];
