import 'package:flutter/material.dart';

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'minesweeper_board.dart';
import 'minesweeper_generator.dart';
import 'minesweeper_solver.dart';

export 'minesweeper_generator.dart'
    show MinesweeperPuzzle, MinesweeperState;
export 'minesweeper_solver.dart' show Known, Board;

/// Phase 5 (§12). Moved after Nonogram and Kakuro because "no-guess" generation
/// is a constraint-solver problem, not a mine-scatter problem.
///
/// Walking into a mine does not end the run here. The ladder and star model
/// (§5) already prices errors — a mine costs a mistake and therefore a star —
/// and instant death would make a 99-mine board a lottery for the last third of
/// it. The mine stays visible so the board still reads honestly.
class MinesweeperModule extends LadderModule {
  final MinesweeperGenerator _generator = MinesweeperGenerator();

  /// §7 calls this out as essential on touch, and it is.
  static const flagFirst = GameSetting(
    key: 'flag_first',
    label: 'Flag-first tap mode',
    type: SettingType.toggle,
    defaultValue: false,
  );

  static const chordTap = GameSetting(
    key: 'chord_tap',
    label: 'Tap a number to open its neighbours',
    type: SettingType.toggle,
    defaultValue: true,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Minesweeper';

  @override
  IconData get icon => Icons.flag_outlined;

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
        boardState: MinesweeperState.fresh(puzzle as MinesweeperPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      MinesweeperBoard(module: this, session: session);

  @override
  List<Widget> buildActions(BuildContext context, GameSession session) =>
      [MinesweeperFlagToggle(module: this, session: session)];

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as MinesweeperState;
    return {
      'width': s.width,
      'height': s.height,
      'opening': s.opening,
      'mines': [for (final m in s.mines) m ? '1' : '0'].join(),
      'known': [for (final k in s.known) k.index.toString()].join(),
      'flags': s.flags.toList()..sort(),
      'detonated': s.detonated.toList()..sort(),
      'flagMode': s.flagMode,
      'lost': s.lost,
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    return GameSession.fromIdentityJson(
      json,
      MinesweeperState(
        width: board['width'] as int,
        height: board['height'] as int,
        opening: board['opening'] as int,
        mines: [
          for (final ch in (board['mines'] as String).split('')) ch == '1',
        ],
        known: [
          for (final ch in (board['known'] as String).split(''))
            Known.values[int.parse(ch)],
        ],
        flags: (board['flags'] as List).cast<int>().toSet(),
        detonated: (board['detonated'] as List).cast<int>().toSet(),
        flagMode: board['flagMode'] as bool? ?? false,
        lost: board['lost'] as bool? ?? false,
      ),
    );
  }

  /// §9: opens one guaranteed-safe cell, using the same deduction engine that
  /// verified the board.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as MinesweeperState;
    if (s.isSolved) return null;

    final cell = MinesweeperSolver.safeCell(s.board, s.known);
    if (cell == null) return null;

    s.flags.remove(cell);
    MinesweeperSolver.reveal(s.board, cell, s.known);
    return HintResult(
      'R${cell ~/ s.width + 1}C${cell % s.width + 1} is safe',
      focus: cell,
    );
  }

  @override
  bool isSolved(GameSession session) =>
      (session.boardState as MinesweeperState).isSolved;

  @override
  String get objective =>
      'Uncover every square that does not hide a mine.';

  @override
  List<String> get howToPlay => const [
        'The board starts completely closed. Tap anywhere to break ground — your first tap is always safe.',
        'An uncovered square shows how many mines touch it, counting all eight neighbours. A blank square touches none, so its neighbours open automatically.',
        'Use those numbers to work out where the mines are. Long-press a square to flag a mine; long-press again to take the flag off.',
        'Hitting a mine ends the game. There is no second chance — every mine is shown, and you start the level again.',
        'You win when every safe square is uncovered. You do not have to flag the mines to finish.',
        'Every board can be solved by reasoning from the opening. You are never forced to guess.',
      ];

  @override
  List<String> get tips => const [
        'A 1 with exactly one closed neighbour left: that neighbour is a mine. A number with as many flags round it as its value: every other neighbour is safe.',
        'Tapping a number that already has all its mines flagged opens the rest of its neighbours at once.',
      ];

  @override
  List<GameSetting> get settings =>
      const [tileSizeSetting, flagFirst, chordTap];
}
