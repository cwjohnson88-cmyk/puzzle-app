import 'package:flutter/material.dart';

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'sudoku_board.dart';
import 'sudoku_generator.dart';
import 'sudoku_solver.dart';

export 'sudoku_generator.dart' show SudokuPuzzle, SudokuState;

/// Phase 2 (§12): the reference implementation. Every later game copies this
/// structure — a pure-Dart generator plus solver that the build tool runs
/// offline, and a thin Flutter module that owns only the board.
class SudokuModule extends LadderModule {
  final SudokuGenerator _generator = SudokuGenerator();

  // 'Highlight duplicates' was retired: since red-means-wrong, a duplicate in a
  // row/column/box is ALWAYS a wrong (red) cell, so the toggle's only visible
  // effect was deepening an already-red stain by ~18/255 — an invisible no-op,
  // and its "meaningful" version (marking the correct cells a wrong digit
  // collides with) fights the hard rule against making correct cells look
  // wrong. The deeper stain for a wrong-and-duplicated cell is kept, always on
  // and unconditional, in the board.

  static const showPencilMarks = GameSetting(
    key: 'show_pencil_marks',
    label: 'Show pencil marks',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const autoRemoveCandidates = GameSetting(
    key: 'auto_remove_candidates',
    label: 'Auto-remove candidates',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const highlightSameDigit = GameSetting(
    key: 'highlight_same_digit',
    label: 'Highlight matching digits',
    type: SettingType.toggle,
    defaultValue: true,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Sudoku';

  @override
  IconData get icon => Icons.grid_on_outlined;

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
        boardState: SudokuState.fresh(puzzle as SudokuPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      SudokuBoard(module: this, session: session);

  @override
  List<Widget> buildActions(BuildContext context, GameSession session) => [
        SudokuUndoButton(session: session),
        SudokuEraseButton(session: session),
        SudokuPencilToggle(session: session),
      ];

  /// Digits are packed as a string rather than a JSON list: an 81-element list
  /// three times over is a lot of bytes to rewrite on every autosave.
  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as SudokuState;
    return {
      'givens': _pack(s.givens),
      'solution': _pack(s.solution),
      'values': _pack(s.values),
      'pencil': s.pencil.join(','),
      'selected': s.selected,
      'pencilMode': s.pencilMode,
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    return GameSession.fromIdentityJson(
      json,
      SudokuState(
        givens: _unpack(board['givens'] as String),
        solution: _unpack(board['solution'] as String),
        values: _unpack(board['values'] as String),
        pencil: (board['pencil'] as String)
            .split(',')
            .map(int.parse)
            .toList(growable: false),
        selected: board['selected'] as int?,
        pencilMode: board['pencilMode'] as bool? ?? false,
      ),
    );
  }

  static String _pack(List<int> cells) => cells.join();

  static List<int> _unpack(String packed) =>
      [for (final unit in packed.codeUnits) unit - 0x30];

  /// §9: reveals one correct cell. Prefers a cell the player could have worked
  /// out themselves, so the hint teaches rather than just fills.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as SudokuState;
    if (s.isSolved) return null;

    // Wrong entries block deduction, so clear one first rather than revealing
    // a cell the player will never reconcile with what is on their board.
    for (var i = 0; i < 81; i++) {
      if (!s.isGiven(i) && s.values[i] != 0 && s.values[i] != s.solution[i]) {
        // A hint is undoable as its own move. Without this, applyHint mutated
        // the board without touching the undo history, so the next Undo
        // reverted an unrelated earlier move instead of the hint.
        s.rememberGroup([i]);
        s.values[i] = 0;
        return HintResult(
          'Removed an incorrect entry at ${_describe(i)}',
          focus: i,
        );
      }
    }

    final deduction = SudokuSolver.nextPlacement(s.values);
    if (deduction == null) return null;

    final autoRemove = shell.settingValue<bool>(id, autoRemoveCandidates);
    final bit = bitOf(deduction.digit);
    s.rememberGroup([
      deduction.cell,
      if (autoRemove)
        for (final p in peers[deduction.cell])
          if (s.pencil[p] & bit != 0) p,
    ]);
    s.values[deduction.cell] = deduction.digit;
    s.pencil[deduction.cell] = 0;
    if (autoRemove) {
      _clearPeerPencil(s, deduction.cell, deduction.digit);
    }
    s.selected = deduction.cell;

    return HintResult(
      '${_describe(deduction.cell)} is ${deduction.digit} '
      '(${deduction.technique.label})',
      focus: deduction.cell,
    );
  }

  static void _clearPeerPencil(SudokuState s, int cell, int digit) {
    final bit = bitOf(digit);
    for (final p in peers[cell]) {
      s.pencil[p] &= ~bit;
    }
  }

  static String _describe(int cell) =>
      'R${cell ~/ 9 + 1}C${cell % 9 + 1}';

  @override
  bool isSolved(GameSession session) =>
      (session.boardState as SudokuState).isSolved;

  @override
  String get objective =>
      'Fill every empty square so no digit repeats in any row, column or 3x3 box.';

  @override
  List<String> get howToPlay => const [
        'The grid is nine rows by nine columns, divided into nine 3x3 boxes. Some digits are printed at the start — those are clues and cannot be changed.',
        'Tap an empty square to select it, then tap a digit on the keypad to enter it. Tapping the same digit again clears the square.',
        'Every row, every column and every 3x3 box must end up holding each digit from 1 to 9 exactly once.',
        'Every puzzle has exactly one answer, and it can always be reached by reasoning. You never have to guess.',
        'A wrong digit turns red the moment you enter it, and costs a star. Erase it — a wrong digit left on the board will send the rest of your reasoning astray.',
      ];

  @override
  List<String> get tips => const [
        'Selecting a square lights every other square holding the same digit, which is the quickest way to see where that digit cannot go.',
        'Pencil mode writes small candidate marks instead of an answer, for squares you have narrowed down but are not sure of.',
        'The small number on each key is how many of that digit are still missing. When all nine are placed, the key disappears.',
      ];

  /// Sudoku offers only two sizes — Normal and one step larger. The shared
  /// three-step control's largest step pushed the digit past the cell; here the
  /// board sizes the digit so it stays centred and never clips at either size.
  static const tileSize = GameSetting(
    key: 'tile_size',
    label: 'Tile size',
    type: SettingType.choice,
    defaultValue: 'Normal',
    choices: ['Normal', 'Large'],
  );

  @override
  List<GameSetting> get settings => const [
        tileSize,
        highlightSameDigit,
        showPencilMarks,
        autoRemoveCandidates,
      ];
}
