import 'package:flutter/material.dart';

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'nonogram_board.dart';
import 'nonogram_generator.dart';
import 'nonogram_solver.dart';

export 'nonogram_generator.dart' show NonogramPuzzle, NonogramState;
export 'nonogram_solver.dart' show Cell;

/// Phase 4 (§12). Needs a real solver to guarantee unique solutions and to rate
/// difficulty; that solver is also what serves the hint.
class NonogramModule extends LadderModule {
  final NonogramGenerator _generator = NonogramGenerator();

  static const autoCross = GameSetting(
    key: 'auto_cross',
    label: 'Cross out completed lines',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const dimCompletedClues = GameSetting(
    key: 'dim_completed_clues',
    label: 'Dim finished clues',
    type: SettingType.toggle,
    defaultValue: true,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Nonogram';

  @override
  IconData get icon => Icons.grid_view_outlined;

  @override
  int get generatorVersion => _generator.generatorVersion;

  @override
  List<Tier> get tiers => _generator.tiers;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) =>
      _generator.generate(tier, seed);

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) =>
      _generator.validate(puzzle);

  @override
  Duration par(TierId tier) => _generator.par(tier);

  @override
  int starsFor(RunRecord run) => defaultStarsFor(run, par(run.tier));

  @override
  GameSession createSession({
    required PuzzleData puzzle,
    required TierId tier,
    required int levelIndex,
    required int seed,
    required String sessionId,
  }) =>
      GameSession(
        sessionId: sessionId,
        gameId: id,
        generatorVersion: generatorVersion,
        tier: tier,
        levelIndex: levelIndex,
        seed: seed,
        boardState: NonogramState.fresh(puzzle as NonogramPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      NonogramBoard(module: this, session: session);

  @override
  List<Widget> buildActions(BuildContext context, GameSession session) =>
      [NonogramModeToggle(session: session)];

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as NonogramState;
    return {
      'size': s.size,
      // One character per cell, three times over, rather than JSON arrays of
      // 400 elements rewritten on every autosave.
      'solution': [for (final v in s.solution) v ? '1' : '0'].join(),
      'marks': [for (final m in s.marks) m.index.toString()].join(),
      'crossing': s.crossing,
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    final size = board['size'] as int;
    final solution = [
      for (final ch in (board['solution'] as String).split('')) ch == '1',
    ];
    final marks = [
      for (final ch in (board['marks'] as String).split(''))
        Cell.values[int.parse(ch)],
    ];
    // Clues are derived, not stored: they are a pure function of the solution,
    // and storing them would just be another thing that could disagree.
    final puzzle = NonogramGeneratorAccess.puzzleFrom(solution, size);

    return GameSession.fromIdentityJson(
      json,
      NonogramState(
        size: size,
        solution: solution,
        rowClues: puzzle.rowClues,
        colClues: puzzle.colClues,
        marks: marks,
        crossing: board['crossing'] as bool? ?? false,
      ),
    );
  }

  /// §9: reveals one correct row or column.
  ///
  /// Uses the same line solver the build tool uses, so a hint can only ever
  /// state something the clues already forced.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as NonogramState;
    if (s.isSolved) return null;

    for (var r = 0; r < s.size; r++) {
      if (s.isRowComplete(r)) continue;
      _revealRow(s, r);
      return HintResult('Filled in row ${r + 1}', focus: r * s.size);
    }
    for (var c = 0; c < s.size; c++) {
      if (s.isColComplete(c)) continue;
      _revealCol(s, c);
      return HintResult('Filled in column ${c + 1}', focus: c);
    }
    return null;
  }

  static void _revealRow(NonogramState s, int r) {
    for (var c = 0; c < s.size; c++) {
      final i = r * s.size + c;
      s.marks[i] = s.solution[i] ? Cell.filled : Cell.empty;
    }
  }

  static void _revealCol(NonogramState s, int c) {
    for (var r = 0; r < s.size; r++) {
      final i = r * s.size + c;
      s.marks[i] = s.solution[i] ? Cell.filled : Cell.empty;
    }
  }

  @override
  bool isSolved(GameSession session) =>
      (session.boardState as NonogramState).isSolved;

  @override
  String get objective =>
      'Use the number clues to work out which squares are filled, and reveal the hidden picture.';

  @override
  List<String> get howToPlay => const [
        'The numbers beside each row and above each column give the runs of filled squares in that line, in order.',
        'A clue of 3 1 means three filled squares, then at least one gap, then one filled square. Gaps can be any length, and the line may start and end empty.',
        'Tap a square to fill it. Drag to fill several at once.',
        'Switch to cross mode to mark squares you have worked out are empty. Crosses cost nothing and are how you keep track — most of the puzzle is deciding what is NOT filled.',
        'Filling a square that is not part of the picture turns it red and costs a star. Crossing a square you should have filled costs nothing.',
        'Every puzzle can be solved one line at a time, by reasoning alone.',
      ];

  @override
  List<String> get tips => const [
        'Start with the biggest clues. In a ten-wide row, a clue of 8 leaves only three positions, and the squares all three share must be filled.',
        'A line\'s clues fade once it is finished, so you can see at a glance what is left.',
      ];

  @override
  List<GameSetting> get settings =>
      const [tileSizeSetting, autoCross, dimCompletedClues];
}

/// Exposes the generator's clue derivation to the module without making it
/// public API for everyone else.
abstract final class NonogramGeneratorAccess {
  static NonogramPuzzle puzzleFrom(List<bool> solution, int size) {
    final rowClues = [
      for (var r = 0; r < size; r++)
        NonogramSolver.clueFor([
          for (var c = 0; c < size; c++) solution[r * size + c],
        ]),
    ];
    final colClues = [
      for (var c = 0; c < size; c++)
        NonogramSolver.clueFor([
          for (var r = 0; r < size; r++) solution[r * size + c],
        ]),
    ];
    return NonogramPuzzle(
      size: size,
      solution: solution,
      rowClues: rowClues,
      colClues: colClues,
    );
  }
}
