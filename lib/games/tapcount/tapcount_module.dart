import 'package:flutter/material.dart';

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'tapcount_board.dart';
import 'tapcount_generator.dart';

export 'tapcount_generator.dart' show TapPuzzle, TapState;

/// TEST FIXTURE — no longer a shipped game.
///
/// Removed from the registry once Sudoku's real counterpart landed, as §12
/// requires, but kept because test/db_test.dart exercises the whole shell
/// against it: it is orders of magnitude cheaper than driving Sudoku or
/// Jigsaw, and it has no assets or images to set up.
///
/// Originally: Phase 1 stub (§12). Not a real game — a deliberately trivial [LadderModule]
/// that exercises every part of the ladder contract: manifest-driven seeds,
/// deterministic generation, save/resume, mistakes, hints, completion, star
/// thresholds, tier unlock, and the generator-version discard path.
///
/// All generation and validation lives in [TapCountGenerator], which has no
/// Flutter dependency so the build tool can run it. Delete this module once
/// Sudoku is the reference implementation.
class TapCountModule extends LadderModule {
  final TapCountGenerator _generator = TapCountGenerator();

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Tap Count';

  @override
  IconData get icon => Icons.touch_app_outlined;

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
  }) {
    final p = puzzle as TapPuzzle;
    return GameSession(
      sessionId: sessionId,
      gameId: id,
      generatorVersion: generatorVersion,
      tier: tier,
      levelIndex: levelIndex,
      seed: seed,
      boardState: TapState(
        target: p.target,
        decoyOnLeft: p.decoyOnLeft,
        taps: 0,
      ),
    );
  }

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      TapCountBoard(module: this, session: session);

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as TapState;
    return {'target': s.target, 'decoyOnLeft': s.decoyOnLeft, 'taps': s.taps};
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    return GameSession.fromIdentityJson(
      json,
      TapState(
        target: board['target'] as int,
        decoyOnLeft: board['decoyOnLeft'] as bool,
        taps: board['taps'] as int,
      ),
    );
  }

  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as TapState;
    if (s.taps >= s.target) return null;
    s.taps++;
    return const HintResult('Counted one for you');
  }

  @override
  List<GameSetting> get settings => const [
        GameSetting(
          key: 'show_target',
          label: 'Show the target number',
          type: SettingType.toggle,
          defaultValue: true,
        ),
        GameSetting(
          key: 'button_shape',
          label: 'Button shape',
          type: SettingType.choice,
          defaultValue: 'Rounded',
          choices: ['Rounded', 'Square'],
        ),
        GameSetting(
          key: 'button_scale',
          label: 'Button size',
          type: SettingType.slider,
          defaultValue: 1.0,
          min: 0.6,
          max: 1.6,
          divisions: 10,
        ),
      ];
}
