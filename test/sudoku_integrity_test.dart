import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';

/// Audits every shipped level WITHOUT using SudokuSolver.
///
/// `sudoku_test.dart` already asserts uniqueness — but it asks the same solver
/// that built the manifest, so a bug in that solver would be invisible to both.
/// This checks the shipped puzzles against the rules of Sudoku directly, which
/// is the only way to answer "is the game's logic wrong?" with evidence.
void main() {
  final rows = [for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) r * 9 + c]];
  final cols = [for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c]];
  final boxes = [
    for (var b = 0; b < 9; b++)
      [
        for (var dr = 0; dr < 3; dr++)
          for (var dc = 0; dc < 3; dc++) ((b ~/ 3) * 3 + dr) * 9 + (b % 3) * 3 + dc,
      ],
  ];
  final allUnits = [...rows, ...cols, ...boxes];
  final neighbours = [
    for (var i = 0; i < 81; i++)
      {
        for (final u in allUnits)
          if (u.contains(i)) ...u,
      }..remove(i),
  ];

  test('every shipped level obeys the rules and admits its own solution',
      () async {
    final manifest = jsonDecode(
      File('assets/manifests/sudoku.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final gen = SudokuGenerator();
    final complaints = <String>[];

    for (final entry in (manifest['tiers'] as Map<String, dynamic>).entries) {
      final seeds = (entry.value as Map<String, dynamic>)['seeds'] as List;
      for (var lv = 0; lv < seeds.length; lv++) {
        final where = '${entry.key} level $lv';
        final puzzle =
            await gen.generate(entry.key, seeds[lv] as int) as SudokuPuzzle;

        for (final unit in allUnits) {
          final digits = {for (final i in unit) puzzle.solution[i]};
          if (digits.length != 9 || digits.contains(0)) {
            complaints.add('$where: solution breaks a unit');
            break;
          }
        }
        for (var i = 0; i < 81; i++) {
          if (puzzle.givens[i] != 0 && puzzle.givens[i] != puzzle.solution[i]) {
            complaints.add('$where: clue at $i contradicts the solution');
            break;
          }
        }

        // Playing perfectly must never produce a clash, at any point.
        final state = SudokuState.fresh(puzzle);
        if (state.conflicts().isNotEmpty) {
          complaints.add('$where: the clues themselves clash');
        }
        for (var i = 0; i < 81; i++) {
          if (state.isGiven(i)) continue;
          state.values[i] = state.solution[i];
          if (state.conflicts().isNotEmpty) {
            complaints.add('$where: a correct digit clashed at cell $i');
            break;
          }
        }
        if (!state.isSolved) complaints.add('$where: perfect play did not solve it');

        // And no empty cell may be starved of every digit.
        final fresh = SudokuState.fresh(puzzle);
        for (var i = 0; i < 81; i++) {
          if (fresh.values[i] != 0) continue;
          final used = {for (final p in neighbours[i]) fresh.values[p]};
          if (!List.generate(9, (d) => d + 1).any((d) => !used.contains(d))) {
            complaints.add('$where: cell $i has no legal digit');
            break;
          }
        }
      }
    }

    expect(complaints, isEmpty, reason: complaints.take(5).join('\n'));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
