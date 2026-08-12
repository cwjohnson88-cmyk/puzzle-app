/// Measures the trade-off the Kakuro layout was tuned on blind.
///
/// The generator settled on runs of at most three because long runs almost
/// never produced a unique grid. Nobody measured what that cost in playable
/// area, and the answer turned out to be almost all of it: 13% of the grid,
/// six white cells on an Easy 7x7. This sweeps run length against wall density
/// and reports BOTH numbers, so the setting can be chosen rather than guessed.
library;

import 'dart:io';

import 'package:puzzle_app/games/kakuro/kakuro_generator.dart';
import 'package:puzzle_app/shell/util/prng.dart';

Future<void> main(List<String> args) async {
  final size = args.isEmpty ? 9 : int.parse(args[0]);
  final tries = args.length > 1 ? int.parse(args[1]) : 600;

  stdout.writeln('grid ${size}x$size, $tries layout attempts each');
  stdout.writeln('maxRun  wall%   unique%   whiteCells  playable%');

  stdout.writeln('-- diagonal lattice --');
  for (final maxRun in [3]) {
    var unique = 0;
    var whiteTotal = 0;
    var built = 0;
    var latticeWhite = 0;
    final prng = Prng.stream(20260805, 1, 'lattice-$maxRun');
    for (var t = 0; t < tries; t++) {
      latticeWhite +=
          KakuroGenerator.debugLattice(prng, size, maxRun).where((b) => !b).length;
      final puzzle = KakuroGenerator.debugAttemptLattice(prng, size, maxRun);
      if (puzzle == null) continue;
      built++;
      final result = await KakuroGenerator().validate(puzzle);
      if (result.uniqueSolution) {
        unique++;
        whiteTotal += puzzle.black.where((b) => !b).length;
      }
    }
    final avgWhite = unique == 0 ? 0.0 : whiteTotal / unique;
    stdout.writeln('lattice maxRun=$maxRun  '
        'layoutWhite=${(latticeWhite / tries).toStringAsFixed(1)} '
        '(${(latticeWhite / tries / (size * size) * 100).toStringAsFixed(0)}%)  '
        'filled=$built  unique=${(unique / tries * 100).toStringAsFixed(1)}%  '
        'uniqueWhite=${avgWhite.toStringAsFixed(1)}');
  }

  if (args.length > 2) return;
  stdout.writeln('-- random scatter --');
  for (final maxRun in [3, 4, 5, 6, 9]) {
    for (final wall in [0.04, 0.08, 0.12, 0.16]) {
      var unique = 0;
      var whiteTotal = 0;
      final prng = Prng.stream(20260805, 1, 'sweep-$maxRun-$wall');
      for (var t = 0; t < tries; t++) {
        final puzzle = KakuroGenerator.debugAttempt(prng, size, maxRun, wall);
        if (puzzle == null) continue;
        final white = puzzle.black.where((b) => !b).length;
        final result = await KakuroGenerator().validate(puzzle);
        if (result.uniqueSolution) {
          unique++;
          whiteTotal += white;
        }
      }
      final avgWhite = unique == 0 ? 0.0 : whiteTotal / unique;
      stdout.writeln('${maxRun.toString().padRight(7)}'
          '${(wall * 100).toStringAsFixed(0).padRight(8)}'
          '${(unique / tries * 100).toStringAsFixed(1).padRight(10)}'
          '${avgWhite.toStringAsFixed(1).padRight(12)}'
          '${(avgWhite / (size * size) * 100).toStringAsFixed(0)}');
    }
  }
}
