import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:puzzle_app/games/sudoku/sudoku_board.dart';
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_solver.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/theme/tokens.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';

/// What the board is allowed to call wrong.
///
/// The player reported putting a digit in the only two squares it could go and
/// being told both were wrong. The puzzles themselves are sound — every shipped
/// level has exactly one solution and a perfect solve never conflicts — so the
/// accusation was coming from the marking, not the logic.
void main() {
  late AppDatabase db;
  late AppServices services;
  late SudokuModule module;
  late SudokuPuzzle puzzle;

  setUpAll(() async {
    puzzle = await SudokuGenerator().generate('easy', 3470965349) as SudokuPuzzle;
  });

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices.bootstrap(db, settings);
    module = SudokuModule()..bindShell(services);
    addTearDown(db.close);
  });

  Future<SudokuState> pump(WidgetTester tester, SudokuState state) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final session = GameSession(
      sessionId: 'mark',
      gameId: module.id,
      generatorVersion: SudokuGenerator.version,
      tier: 'easy',
      levelIndex: 0,
      seed: 3470965349,
      boardState: state,
    );
    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        // The real play screen, because the erase button lives in the chrome
        // the shell builds, not in the board.
        home: PlayScreen(module: module, session: session),
      ),
    ));
    await tester.pumpAndSettle();
    return state;
  }

  Color digitColour(WidgetTester tester, int cell) {
    final text = tester.widget<Text>(find.descendant(
      of: find.byKey(ValueKey('sudoku-cell-$cell')),
      matching: find.byType(Text),
    ));
    return text.style!.color!;
  }

  Color errorColour(WidgetTester tester) =>
      PuzzleTokens.of(tester.element(find.byType(SudokuBoard))).error;

  /// The digit inside a cell, ignoring the pencil-mark grid.

  /// A cell whose true digit already sits, wrongly, somewhere else in its row.
  ({int right, int wrong, int digit}) findClash() {
    for (var r = 0; r < 9; r++) {
      final empties = [
        for (var c = 0; c < 9; c++)
          if (puzzle.givens[r * 9 + c] == 0) r * 9 + c,
      ];
      for (final right in empties) {
        final digit = puzzle.solution[right];
        for (final wrong in empties) {
          if (wrong == right) continue;
          if (puzzle.solution[wrong] == digit) continue;
          return (right: right, wrong: wrong, digit: digit);
        }
      }
    }
    throw StateError('no clash available in this puzzle');
  }

  testWidgets('a correct digit is never marked wrong because a wrong copy of '
      'it sits in the same row', (tester) async {
    final clash = findClash();
    final state = SudokuState.fresh(puzzle);
    // The player puts the digit in its true home...
    state.values[clash.right] = clash.digit;
    // ...and the same digit is also sitting, wrongly, elsewhere in that row.
    state.values[clash.wrong] = clash.digit;
    await pump(tester, state);

    expect(
      digitColour(tester, clash.wrong),
      errorColour(tester),
      reason: 'the wrong one must be called wrong',
    );
    expect(
      digitColour(tester, clash.right),
      isNot(errorColour(tester)),
      reason: 'the correct one is not wrong, whatever else is on the board',
    );
  });

  testWidgets('the erase button clears the selected cell', (tester) async {
    final state = SudokuState.fresh(puzzle);
    final cell = [for (var i = 0; i < 81; i++) if (puzzle.givens[i] == 0) i].first;
    state.selected = cell;
    state.values[cell] = 1 + (puzzle.solution[cell] % 9); // deliberately wrong
    await pump(tester, state);

    expect(digitColour(tester, cell), errorColour(tester));
    await tester.tap(find.byKey(const ValueKey('sudoku-erase')));
    await tester.pumpAndSettle();

    expect(state.values[cell], 0);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('sudoku-cell-$cell')),
        matching: find.byType(Text),
      ),
      findsNothing,
      reason: 'the cell is empty now',
    );
  });

  testWidgets('the erase button is dead until there is something to erase',
      (tester) async {
    final state = SudokuState.fresh(puzzle);
    state.selected = [for (var i = 0; i < 81; i++) if (puzzle.givens[i] != 0) i].first;
    await pump(tester, state);

    final button = tester.widget<IconButton>(
      find.byKey(const ValueKey('sudoku-erase')),
    );
    expect(button.onPressed, isNull, reason: 'a clue is not erasable');
  });

  testWidgets('a finished digit leaves the pad instead of greying out',
      (tester) async {
    final state = SudokuState.fresh(puzzle);
    const digit = 5;
    for (var i = 0; i < 81; i++) {
      if (puzzle.solution[i] == digit) state.values[i] = digit;
    }
    await pump(tester, state);

    expect(
      find.byKey(const ValueKey('sudoku-pad-$digit')),
      findsNothing,
      reason: 'all nine are placed; the key has no job left',
    );
    // The others must still be exactly where they were.
    for (var d = 1; d <= 9; d++) {
      if (d == digit) continue;
      expect(find.byKey(ValueKey('sudoku-pad-$d')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('sudoku-pad-erase')), findsOneWidget);
  });

  testWidgets('a given is never marked wrong', (tester) async {
    final state = SudokuState.fresh(puzzle);
    // Find a given, and drop a duplicate of it into its own row.
    late int given, victim;
    outer:
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        final i = r * 9 + c;
        if (puzzle.givens[i] == 0) continue;
        for (final p in peers[i]) {
          if (p ~/ 9 != r) continue;
          if (puzzle.givens[p] != 0) continue;
          given = i;
          victim = p;
          break outer;
        }
      }
    }
    state.values[victim] = puzzle.givens[given];
    await pump(tester, state);

    expect(digitColour(tester, victim), errorColour(tester));
    expect(
      digitColour(tester, given),
      isNot(errorColour(tester)),
      reason: 'a clue cannot be a mistake',
    );
  });
}
