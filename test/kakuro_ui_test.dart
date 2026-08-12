import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/kakuro/kakuro_board.dart';
import 'package:puzzle_app/games/kakuro/kakuro_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// Drives the Kakuro board: selecting cells, entering digits, and the digit pad.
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

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PuzzleApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> openLevel(WidgetTester tester) async {
    await tester.tap(find.text('Kakuro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  KakuroState stateOf(WidgetTester tester) =>
      tester.widget<KakuroBoard>(find.byType(KakuroBoard)).session.boardState
          as KakuroState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<KakuroBoard>(find.byType(KakuroBoard)).session;

  Finder cellAt(int i) => find.byKey(ValueKey('kakuro-cell-$i'));

  int firstWhite(KakuroState s) => s.black.indexOf(false);

  testWidgets('opens a real puzzle with walls and white cells', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    expect(state.size, 7);
    expect(state.black.where((b) => b).length, greaterThan(0));
    expect(state.black.where((b) => !b).length, greaterThan(5));
    expect(state.isSolved, isFalse);
    // Wall cells are not tappable, so they have no key.
    expect(cellAt(0), findsNothing, reason: 'the top-left corner is a wall');
  });

  testWidgets('tapping a white cell selects it', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final white = firstWhite(stateOf(tester));
    await tester.tap(cellAt(white));
    await tester.pumpAndSettle();
    expect(stateOf(tester).selected, white);
  });

  testWidgets('entering the correct digit costs nothing, a wrong one is a '
      'mistake', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final white = firstWhite(state);
    final correct = state.solution[white];

    await tester.tap(cellAt(white));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('kakuro-pad-$correct')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], correct);
    expect(sessionOf(tester).mistakes, 0);

    // Re-tapping the same digit clears it.
    await tester.tap(find.byKey(ValueKey('kakuro-pad-$correct')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], 0);

    final wrong = correct == 9 ? 8 : 9;
    await tester.tap(find.byKey(ValueKey('kakuro-pad-$wrong')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], wrong);
    expect(sessionOf(tester).mistakes, 1);
  });

  testWidgets('the erase key clears a cell', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final white = firstWhite(state);
    await tester.tap(cellAt(white));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('kakuro-pad-${state.solution[white]}')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], isNot(0));

    await tester.tap(find.byKey(const ValueKey('kakuro-pad-erase')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], 0);
  });

  testWidgets('the erase button clears the selected cell', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final white = firstWhite(state);
    await tester.tap(cellAt(white));
    await tester.pumpAndSettle();

    // A deliberately wrong digit, which is exactly what needs erasing.
    await tester.tap(find.byKey(
      ValueKey('kakuro-pad-${state.solution[white] == 9 ? 1 : 9}'),
    ));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], isNot(0));

    await tester.tap(find.byKey(const ValueKey('kakuro-erase')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).values[white], 0);

    final button = tester.widget<IconButton>(
      find.byKey(const ValueKey('kakuro-erase')),
    );
    expect(button.onPressed, isNull, reason: 'nothing left to erase');
  });

  testWidgets('arrow keys walk past walls to the next playable cell',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final white = firstWhite(state);
    await tester.tap(cellAt(white));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    final selected = stateOf(tester).selected;
    expect(selected, isNotNull);
    expect(stateOf(tester).black[selected!], isFalse,
        reason: 'selection must never land on a wall');
  });

  testWidgets('filling in the solution completes the level', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    for (var i = 0; i < state.values.length; i++) {
      if (state.black[i]) continue;
      if (stateOf(tester).values[i] == state.solution[i]) continue;
      await tester.tap(cellAt(i));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('kakuro-pad-${state.solution[i]}')));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(stateOf(tester).isSolved, isTrue);
    expect(sessionOf(tester).isComplete, isTrue);
    expect(find.text('Solved'), findsOneWidget);
  });
}
