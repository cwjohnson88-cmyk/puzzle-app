import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/sudoku/sudoku_board.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_solver.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/theme/tokens.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// Plays real Sudoku through the real widgets: taps cells, taps the number pad,
/// types on the keyboard, and finishes a puzzle. Nothing here reaches past the
/// UI, so it fails if the board, the shell chrome, or persistence come apart.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices(
      db: db,
      settings: settings,
      unlock: UnlockService(db),
      scores: ScoreService(db),
      hints: HintService(settings),
      sessions: SessionRepository(db),
      manifests: SeedManifestLoader(
        readAsset: (path) async =>
            manifests[path] ?? (throw StateError('no manifest for $path')),
      ),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
  });

  tearDown(() => db.close());

  /// A desktop-sized surface, so the grid and the number pad both fit.
  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PuzzleApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> openFirstLevel(WidgetTester tester) async {
    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  SudokuState stateOf(WidgetTester tester) =>
      tester.widget<SudokuBoard>(find.byType(SudokuBoard)).session.boardState
          as SudokuState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<SudokuBoard>(find.byType(SudokuBoard)).session;

  Future<void> tapCell(WidgetTester tester, int index) async {
    await tester.tap(find.byKey(ValueKey('sudoku-cell-$index')));
    await tester.pump();
  }

  Future<void> tapDigit(WidgetTester tester, int digit) async {
    await tester.tap(find.byKey(ValueKey('sudoku-pad-$digit')));
    await tester.pump();
  }

  testWidgets('opens a real generated puzzle', (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    expect(find.text('Sudoku · Easy 1'), findsOneWidget);

    final state = stateOf(tester);
    final clues = state.givens.where((v) => v != 0).length;
    expect(clues, inInclusiveRange(30, 45));
    expect(state.values, state.givens);
  });

  testWidgets('a wrong digit is counted as a mistake', (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final cell = state.values.indexOf(0);
    final wrong = state.solution[cell] == 9 ? 8 : 9;

    await tapCell(tester, cell);
    await tapDigit(tester, wrong);
    await tester.pumpAndSettle();

    expect(sessionOf(tester).mistakes, 1);
    expect(find.text('1 mistake'), findsOneWidget);

    // Tapping the same digit again clears the cell rather than adding another
    // mistake — re-entry is a correction, not a new guess.
    await tapDigit(tester, wrong);
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[cell], 0);
    expect(sessionOf(tester).mistakes, 1);
  });

  testWidgets('givens cannot be overwritten', (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final given = state.givens.indexWhere((v) => v != 0);
    final before = state.values[given];

    await tapCell(tester, given);
    await tapDigit(tester, before == 1 ? 2 : 1);
    await tester.pumpAndSettle();

    expect(stateOf(tester).values[given], before);
    expect(sessionOf(tester).mistakes, 0);
  });

  testWidgets('pencil mode writes candidates instead of answers',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    final cell = stateOf(tester).values.indexOf(0);
    await tapCell(tester, cell);
    await tapDigit(tester, 4);
    await tapDigit(tester, 7);
    await tester.pumpAndSettle();

    final state = stateOf(tester);
    expect(state.values[cell], 0, reason: 'no answer was committed');
    expect(state.pencil[cell], (1 << 3) | (1 << 6));
    expect(sessionOf(tester).mistakes, 0);

    // Tapping a pencilled digit again removes it.
    await tapDigit(tester, 4);
    await tester.pumpAndSettle();
    expect(stateOf(tester).pencil[cell], 1 << 6);
  });

  testWidgets('the keyboard drives the grid on desktop', (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    await tapCell(tester, 0);

    // Right twice, down once: from R1C1 to R2C3.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(stateOf(tester).selected, 11);

    // Arrows wrap rather than dead-ending at the edge.
    await tapCell(tester, 8);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(stateOf(tester).selected, 0);

    // Typing a digit enters it; backspace clears it.
    final state = stateOf(tester);
    final cell = state.values.indexOf(0);
    await tapCell(tester, cell);
    final correct = state.solution[cell];
    await tester.sendKeyEvent(
      LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + correct),
    );
    await tester.pump();
    expect(stateOf(tester).values[cell], correct);

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(stateOf(tester).values[cell], 0);

    // Space toggles pencil mode.
    expect(stateOf(tester).pencilMode, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(stateOf(tester).pencilMode, isTrue);
  });

  testWidgets('a hint fills a correct cell and spends the budget',
      (tester) async {
    await services.settings.set(SettingsStore.kHintsEnabled, true);
    await pumpApp(tester);
    await openFirstLevel(tester);

    await tester.tap(find.byIcon(Icons.lightbulb_outline));
    await tester.pumpAndSettle();

    final state = stateOf(tester);
    final filled = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0 && state.values[i] != 0) i,
    ];
    expect(filled.length, 1);
    expect(state.values[filled.single], state.solution[filled.single]);
    expect(sessionOf(tester).hintsUsed, 1);
    expect(sessionOf(tester).mistakes, 0, reason: 'a hint is not a mistake');
  });

  /// Colour of the digit rendered in a cell, or null if the cell is empty.
  Color? digitColour(WidgetTester tester, int cell) {
    final texts = find.descendant(
      of: find.byKey(ValueKey('sudoku-cell-$cell')),
      matching: find.byType(Text),
    );
    if (texts.evaluate().isEmpty) return null;
    return tester.widget<Text>(texts.first).style?.color;
  }

  testWidgets('a wrong entry is visibly marked, not just silently counted',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    // Find an empty cell and a wrong digit that does NOT duplicate anywhere in
    // its row, column or box — the common case, and the one that used to render
    // identically to a correct answer.
    int? cell;
    int? wrong;
    for (var i = 0; i < 81 && cell == null; i++) {
      if (state.givens[i] != 0) continue;
      for (var d = 1; d <= 9; d++) {
        if (d == state.solution[i]) continue;
        final clashes = peers[i].any((p) => state.values[p] == d);
        if (!clashes) {
          cell = i;
          wrong = d;
          break;
        }
      }
    }
    expect(cell, isNotNull, reason: 'need a non-conflicting wrong digit');

    await tapCell(tester, cell!);
    await tapDigit(tester, wrong!);
    await tester.pumpAndSettle();

    expect(sessionOf(tester).mistakes, 1);
    final tokens = PuzzleTokens.of(
      tester.element(find.byType(SudokuBoard)),
    );
    expect(
      digitColour(tester, cell),
      tokens.error,
      reason: 'the player lost a star here and must be able to see where',
    );
  });

  testWidgets('a digit stays usable when a wrong copy fills its last slot',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    // Pick the digit with the most empty cells left, so there is somewhere to
    // put a wrong copy and still somewhere that genuinely needs it.
    var digit = 1;
    var best = -1;
    for (var d = 1; d <= 9; d++) {
      final missing = [
        for (var i = 0; i < 81; i++)
          if (state.givens[i] == 0 && state.solution[i] == d) i,
      ].length;
      if (missing > best) {
        best = missing;
        digit = d;
      }
    }
    expect(best, greaterThanOrEqualTo(2));

    final needsIt = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0 && state.solution[i] == digit) i,
    ];
    final target = needsIt.first;

    // Fill every other home of this digit correctly, then put one wrong copy
    // somewhere else, so nine of them are on the board.
    for (final i in needsIt.skip(1)) {
      state.values[i] = digit;
    }
    final decoy = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0 &&
            state.values[i] == 0 &&
            i != target &&
            state.solution[i] != digit) i,
    ].first;
    state.values[decoy] = digit;
    sessionOf(tester).markChanged();
    await tester.pumpAndSettle();

    // Nine copies are on the board, but one is wrong, so the digit is NOT done.
    await tapCell(tester, target);
    await tapDigit(tester, digit);
    await tester.pumpAndSettle();

    expect(
      stateOf(tester).values[target],
      digit,
      reason: 'a wrong copy must not lock the player out of a digit they need',
    );
  });

  testWidgets('undo reverts entries but never refunds a mistake',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final cell = state.values.indexOf(0);
    final wrong = state.solution[cell] == 9 ? 8 : 9;

    // Nothing to undo yet.
    expect(
      tester.widget<IconButton>(find.byKey(const ValueKey('sudoku-undo')))
          .onPressed,
      isNull,
    );

    await tapCell(tester, cell);
    await tapDigit(tester, wrong);
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[cell], wrong);
    expect(sessionOf(tester).mistakes, 1);

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();

    expect(stateOf(tester).values[cell], 0, reason: 'the entry is reverted');
    expect(
      sessionOf(tester).mistakes,
      1,
      reason: 'undo restores the board, not the record — otherwise a player '
          'could try all nine digits and keep a clean sheet',
    );
  });

  testWidgets('undo walks back several moves, including pencil marks',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final cell = state.values.indexOf(0);
    final correct = state.solution[cell];

    await tapCell(tester, cell);
    await tapDigit(tester, correct);
    await tester.pumpAndSettle();

    // Switch to pencil mode on another cell and add two marks.
    final other = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0 && i != cell) i,
    ].first;
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tapCell(tester, other);
    await tapDigit(tester, 3);
    await tapDigit(tester, 6);
    await tester.pumpAndSettle();
    expect(stateOf(tester).pencil[other], (1 << 2) | (1 << 5));

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).pencil[other], 1 << 2);

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).pencil[other], 0);

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[cell], 0, reason: 'back to the first move');

    // History exhausted, so the button switches off again.
    expect(
      tester.widget<IconButton>(find.byKey(const ValueKey('sudoku-undo')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('ctrl+z undoes from the keyboard', (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final cell = state.values.indexOf(0);
    await tapCell(tester, cell);
    await tapDigit(tester, state.solution[cell]);
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[cell], isNot(0));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(stateOf(tester).values[cell], 0);
  });

  testWidgets('solving the grid completes the level and records the run',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final blanks = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0) i,
    ];
    expect(blanks, isNotEmpty);

    for (final cell in blanks) {
      await tapCell(tester, cell);
      await tapDigit(tester, state.solution[cell]);
    }
    await tester.pumpAndSettle();

    expect(find.text('Solved'), findsOneWidget);

    final level = await db.levelFor('sudoku', 'easy', 0);
    expect(level, isNotNull);
    expect(level!.stars, 3, reason: 'no mistakes, no hints, inside par');
    expect(level.generatorVersion, 1);
    expect(await db.countRuns('sudoku'), 1);

    // The finished session must not linger; the run row supersedes it.
    expect(await services.sessions.listFor('sudoku'), isEmpty);
  });

  testWidgets('a part-finished grid survives leaving the screen',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final blanks = [
      for (var i = 0; i < 81; i++)
        if (state.givens[i] == 0) i,
    ].take(4).toList();

    for (final cell in blanks) {
      await tapCell(tester, cell);
      await tapDigit(tester, state.solution[cell]);
    }
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();

    final resumed = stateOf(tester);
    for (final cell in blanks) {
      expect(resumed.values[cell], resumed.solution[cell]);
    }
  });

  testWidgets('undo restores the peer pencil marks auto-remove stripped',
      (tester) async {
    // Entering a digit with auto-remove on strips that candidate from up to
    // twenty peers. Remembering only the entered cell used to make Undo put
    // the digit back while leaving those peer marks destroyed for good.
    await services.settings
        .setGameSetting('sudoku', SudokuModule.autoRemoveCandidates, true);
    await pumpApp(tester);
    await openFirstLevel(tester);

    final state = stateOf(tester);
    final target = state.values.indexOf(0);
    final digit = state.solution[target];
    // A peer of the target that is empty, so its pencil mark is real and this
    // is not testing a mark nothing would render.
    final peer =
        peers[target].firstWhere((p) => state.values[p] == 0);
    state.pencil[peer] = bitOf(digit) | bitOf(otherDigit(digit));
    sessionOf(tester).markChanged();
    await tester.pumpAndSettle();

    await tapCell(tester, target);
    await tapDigit(tester, digit); // correct -> auto-remove runs
    await tester.pumpAndSettle();
    expect(stateOf(tester).pencil[peer] & bitOf(digit), 0,
        reason: 'the candidate was stripped, which is the feature working');

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();

    final after = stateOf(tester);
    expect(after.values[target], 0, reason: 'the entry is undone');
    expect(after.pencil[peer], bitOf(digit) | bitOf(otherDigit(digit)),
        reason: 'and the peer pencil marks come back with it');
  });

  testWidgets('a spent hint is undoable as its own move', (tester) async {
    // applyHint used to mutate the board without touching the undo history, so
    // the next Undo reverted an unrelated earlier move instead of the hint.
    await services.settings
        .set(SettingsStore.kHintsEnabled, true);
    await pumpApp(tester);
    await openFirstLevel(tester);

    // Make one ordinary move first, so "undo reverts the hint, not this" is a
    // real distinction.
    final state = stateOf(tester);
    final firstCell = state.values.indexOf(0);
    await tapCell(tester, firstCell);
    await tapDigit(tester, state.solution[firstCell]);
    await tester.pumpAndSettle();

    final module =
        installedModules.whereType<SudokuModule>().first;
    final hinted = module.applyHint(sessionOf(tester));
    sessionOf(tester).markChanged();
    await tester.pumpAndSettle();
    expect(hinted, isNotNull);
    final hintCell = hinted!.focus as int;
    expect(stateOf(tester).values[hintCell], isNot(0));

    await tester.tap(find.byKey(const ValueKey('sudoku-undo')));
    await tester.pumpAndSettle();

    final after = stateOf(tester);
    expect(after.values[hintCell], 0,
        reason: 'undo reverts the hint itself');
    expect(after.values[firstCell], after.solution[firstCell],
        reason: 'and leaves the earlier move alone');
  });

  testWidgets('a digit typed before any cell is tapped is not dropped',
      (tester) async {
    await pumpApp(tester);
    await openFirstLevel(tester);

    // A freshly opened board has no caret. The keyboard used to drop the first
    // digit and backspace here because _enter/_erase bail on a null selection.
    expect(stateOf(tester).selected, isNull);

    final state = stateOf(tester);
    var firstPlayable = 0;
    while (state.isGiven(firstPlayable)) {
      firstPlayable++;
    }
    final digit = state.solution[firstPlayable];

    await tester.sendKeyEvent(_digitKeys[digit - 1]);
    await tester.pumpAndSettle();

    final after = stateOf(tester);
    expect(after.selected, firstPlayable,
        reason: 'the caret defaulted to the first playable cell');
    expect(after.values[firstPlayable], digit,
        reason: 'and the first keypress landed');
  });
}

/// Any digit that is not [digit], for seeding a second pencil mark.
int otherDigit(int digit) => digit == 9 ? 1 : digit + 1;

const _digitKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];
