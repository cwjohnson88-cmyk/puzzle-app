import 'package:flutter/material.dart';

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'kakuro_board.dart';
import 'kakuro_generator.dart';
import 'kakuro_solver.dart';

export 'kakuro_generator.dart' show KakuroPuzzle, KakuroState, KakuroLayout;

/// Phase 4 (§12). Like Nonogram, it needs a real solver to guarantee unique
/// solutions; that solver also serves the hint.
class KakuroModule extends LadderModule {
  final KakuroGenerator _generator = KakuroGenerator();

  static const showRunTotals = GameSetting(
    key: 'show_run_totals',
    label: 'Show running totals',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const highlightRun = GameSetting(
    key: 'highlight_run',
    label: 'Highlight the selected run',
    type: SettingType.toggle,
    defaultValue: true,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Kakuro';

  @override
  IconData get icon => Icons.calculate_outlined;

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
        boardState: KakuroState.fresh(puzzle as KakuroPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      KakuroBoard(module: this, session: session);

  @override
  List<Widget> buildActions(BuildContext context, GameSession session) =>
      [KakuroPencilToggle(session: session)];

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as KakuroState;
    return {
      'size': s.size,
      'black': [for (final b in s.black) b ? '1' : '0'].join(),
      'solution': s.solution.join(','),
      'rightSum': s.rightSum.join(','),
      'downSum': s.downSum.join(','),
      'values': s.values.join(','),
      'pencil': s.pencil.join(','),
      'selected': s.selected,
      'pencilMode': s.pencilMode,
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    List<int> ints(String key) =>
        (board[key] as String).split(',').map(int.parse).toList();

    return GameSession.fromIdentityJson(
      json,
      KakuroState(
        size: board['size'] as int,
        black: [
          for (final ch in (board['black'] as String).split('')) ch == '1',
        ],
        solution: ints('solution'),
        rightSum: ints('rightSum'),
        downSum: ints('downSum'),
        values: ints('values'),
        pencil: ints('pencil'),
        selected: board['selected'] as int?,
        pencilMode: board['pencilMode'] as bool? ?? false,
      ),
    );
  }

  /// §9: reveals one cell.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as KakuroState;
    if (s.isSolved) return null;

    // Clear a wrong entry first — leaving it would make the revealed cell
    // contradict what is already on the board.
    for (var i = 0; i < s.values.length; i++) {
      if (s.black[i]) continue;
      if (s.values[i] != 0 && s.values[i] != s.solution[i]) {
        s.values[i] = 0;
        return HintResult(
          'Removed an incorrect entry at ${_describe(s, i)}',
          focus: i,
        );
      }
    }

    for (var i = 0; i < s.values.length; i++) {
      if (s.black[i] || s.values[i] != 0) continue;
      s.values[i] = s.solution[i];
      s.pencil[i] = 0;
      s.selected = i;
      return HintResult(
        '${_describe(s, i)} is ${s.solution[i]}',
        focus: i,
      );
    }
    return null;
  }

  static String _describe(KakuroState s, int cell) =>
      'R${cell ~/ s.size + 1}C${cell % s.size + 1}';

  /// Digits still available in the run containing [cell] in [direction].
  /// Drives the board's "what can go here" affordance.
  static int candidatesFor(KakuroState s, int cell) {
    var mask = KakuroSolver.allDigits;
    for (final run in runsThrough(s, cell)) {
      var used = 0;
      var remaining = run.sum;
      var blanks = 0;
      for (final c in run.cells) {
        final v = s.values[c];
        if (v == 0) {
          blanks++;
        } else {
          used |= KakuroSolver.bitOf(v);
          remaining -= v;
        }
      }
      var runMask = 0;
      for (final combo in Combos.forRun(run.length, run.sum)) {
        if (combo & used != used) continue;
        runMask |= combo & ~used;
      }
      mask &= runMask;
      if (blanks == 1) {
        // Only one blank left: the digit is forced by arithmetic.
        mask &= (remaining >= 1 && remaining <= 9)
            ? KakuroSolver.bitOf(remaining)
            : 0;
      }
    }
    return mask;
  }

  /// The across and down runs a white cell belongs to, in grid coordinates.
  static List<Run> runsThrough(KakuroState s, int cell) {
    if (s.black[cell]) return const [];
    final size = s.size;
    final r = cell ~/ size, c = cell % size;
    final out = <Run>[];

    var startC = c;
    while (startC > 0 && !s.black[r * size + startC - 1]) {
      startC--;
    }
    final across = <int>[];
    for (var cc = startC; cc < size && !s.black[r * size + cc]; cc++) {
      across.add(r * size + cc);
    }
    if (across.length >= 2) {
      out.add(Run(across, s.rightSum[r * size + startC - 1]));
    }

    var startR = r;
    while (startR > 0 && !s.black[(startR - 1) * size + c]) {
      startR--;
    }
    final down = <int>[];
    for (var rr = startR; rr < size && !s.black[rr * size + c]; rr++) {
      down.add(rr * size + c);
    }
    if (down.length >= 2) {
      out.add(Run(down, s.downSum[(startR - 1) * size + c]));
    }
    return out;
  }

  @override
  List<GameSetting> get settings => const [showRunTotals, highlightRun];
}
