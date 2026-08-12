import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_board.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_module.dart';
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

/// Drives the Minesweeper board: digging, flagging, and chording.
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
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PuzzleApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> openLevel(WidgetTester tester) async {
    await tester.tap(find.text('Minesweeper'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  MinesweeperState stateOf(WidgetTester tester) =>
      tester.widget<MinesweeperBoard>(find.byType(MinesweeperBoard))
          .session
          .boardState as MinesweeperState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<MinesweeperBoard>(find.byType(MinesweeperBoard)).session;

  Finder cellAt(int i) => find.byKey(ValueKey('mine-cell-$i'));

  int firstHiddenSafe(MinesweeperState s) {
    for (var i = 0; i < s.mines.length; i++) {
      if (!s.mines[i] && s.known[i] == Known.hidden) return i;
    }
    return -1;
  }

  testWidgets('opens fully closed, and the first tap breaks ground',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    expect(state.width, 9);
    expect(state.mineCount, 10);
    expect(state.started, isFalse);
    expect(
      state.known.every((k) => k != Known.revealed),
      isTrue,
      reason: 'Minesweeper starts with every square closed',
    );

    // The first tap spends the puzzle's guaranteed opening, so a region opens
    // wherever it lands.
    await tester.tap(cellAt(state.opening));
    await tester.pumpAndSettle();
    final after = stateOf(tester);
    expect(after.known[after.opening], Known.revealed);
    expect(after.known.where((k) => k == Known.revealed).length,
        greaterThan(1));
    expect(after.isSolved, isFalse);
  });

  testWidgets('the very first tap can never detonate', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final mine = stateOf(tester).mines.indexOf(true);
    await tester.tap(cellAt(mine));
    await tester.pumpAndSettle();

    expect(stateOf(tester).lost, isFalse,
        reason: 'classic Minesweeper never kills you on move one');
    expect(sessionOf(tester).mistakes, 0);
    expect(stateOf(tester).started, isTrue);
  });

  testWidgets('tapping a hidden safe cell digs it', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final target = firstHiddenSafe(stateOf(tester));
    expect(target, greaterThanOrEqualTo(0));

    await tester.tap(cellAt(target));
    await tester.pumpAndSettle();

    expect(stateOf(tester).known[target], Known.revealed);
    expect(sessionOf(tester).mistakes, 0);
  });

  testWidgets('long press flags a cell and pressing again unflags it',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final target = firstHiddenSafe(stateOf(tester));

    await tester.longPress(cellAt(target));
    await tester.pumpAndSettle();
    expect(stateOf(tester).flags, contains(target));
    expect(stateOf(tester).known[target], Known.hidden,
        reason: 'flagging must not dig');

    await tester.longPress(cellAt(target));
    await tester.pumpAndSettle();
    expect(stateOf(tester).flags, isNot(contains(target)));
  });

  testWidgets('a flagged cell cannot be dug by accident', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final target = firstHiddenSafe(stateOf(tester));
    await tester.longPress(cellAt(target));
    await tester.pumpAndSettle();

    await tester.tap(cellAt(target));
    await tester.pumpAndSettle();
    expect(stateOf(tester).known[target], Known.hidden,
        reason: 'a flag is a deliberate "do not dig here"');
  });

  testWidgets('one mine ends the game, and Try again restarts it',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    // Break ground first: the opening tap is free by design.
    await tester.tap(cellAt(stateOf(tester).opening));
    await tester.pumpAndSettle();

    final mine = stateOf(tester).mines.indexOf(true);
    await tester.tap(cellAt(mine));
    await tester.pumpAndSettle();

    expect(stateOf(tester).lost, isTrue);
    expect(stateOf(tester).detonated, contains(mine));
    expect(sessionOf(tester).mistakes, 1);
    expect(sessionOf(tester).isComplete, isFalse);
    expect(find.text('Boom'), findsOneWidget);

    // The field is not merely dead, it is gone: the loss screen replaces the
    // board rather than covering it.
    expect(find.byKey(ValueKey('mine-cell-$mine')), findsNothing);
    expect(
      find.byKey(const ValueKey('mine-cell-0')),
      findsNothing,
      reason: 'no board is left to tap at',
    );

    await tester.tap(find.byKey(const ValueKey('mine-retry')));
    await tester.pumpAndSettle();

    final fresh = stateOf(tester);
    expect(fresh.lost, isFalse);
    expect(fresh.started, isFalse, reason: 'back to a closed board');
    expect(fresh.detonated, isEmpty);
    expect(find.text('Boom'), findsNothing);
  });

  testWidgets('flag-first mode swaps tap and long press', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    await services.settings.setGameSetting(
      'minesweeper',
      MinesweeperModule.flagFirst,
      true,
    );
    await tester.pumpAndSettle();

    final target = firstHiddenSafe(stateOf(tester));
    await tester.tap(cellAt(target));
    await tester.pumpAndSettle();

    expect(stateOf(tester).flags, contains(target),
        reason: 'flag-first means a tap plants a flag');
    expect(stateOf(tester).known[target], Known.hidden);
  });

  testWidgets('digging every safe cell completes the level', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    for (var i = 0; i < state.mines.length; i++) {
      if (state.mines[i]) continue;
      if (stateOf(tester).known[i] == Known.revealed) continue;
      await tester.tap(cellAt(i));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(stateOf(tester).isSolved, isTrue);
    expect(sessionOf(tester).isComplete, isTrue);
    expect(find.text('Solved'), findsOneWidget);
  });
}
