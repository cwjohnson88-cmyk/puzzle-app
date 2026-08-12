import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/nonogram/nonogram_board.dart';
import 'package:puzzle_app/games/nonogram/nonogram_module.dart';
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
import 'package:puzzle_app/shell/theme/tokens.dart';

/// Drives the Nonogram board. Painting squares by dragging is the whole input
/// method for this game, and none of it had ever been exercised.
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
    await tester.tap(find.text('Nonogram'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  NonogramState stateOf(WidgetTester tester) =>
      tester.widget<NonogramBoard>(find.byType(NonogramBoard))
          .session
          .boardState as NonogramState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<NonogramBoard>(find.byType(NonogramBoard)).session;

  Finder cellAt(int i) => find.byKey(ValueKey('nono-cell-$i'));

  testWidgets('a wrong fill is shown, not just counted', (tester) async {
    // The shell docks a star for it, so the board owes the player the truth —
    // and in a nonogram a wrong square is a false premise under every line the
    // player reads afterwards.
    await pumpApp(tester);
    await openLevel(tester);
    final state = stateOf(tester);

    final wrong = [
      for (var i = 0; i < state.solution.length; i++)
        if (!state.solution[i]) i,
    ].first;
    final right = [
      for (var i = 0; i < state.solution.length; i++)
        if (state.solution[i]) i,
    ].first;

    state.marks[wrong] = Cell.filled;
    state.marks[right] = Cell.filled;
    sessionOf(tester).markChanged();
    await tester.pumpAndSettle();

    Color fillOf(int index) {
      final box = tester.widget<Container>(find.descendant(
        of: cellAt(index),
        matching: find.byType(Container),
      ));
      return (box.decoration! as BoxDecoration).color!;
    }

    final tokens = PuzzleTokens.of(tester.element(find.byType(NonogramBoard)));
    expect(fillOf(wrong), tokens.error,
        reason: 'a square that is not in the picture must say so');
    expect(fillOf(right), isNot(tokens.error),
        reason: 'and a correct one must not');
  });


  testWidgets('opens a 5x5 grid with nothing marked', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    expect(state.size, 5);
    expect(state.marks.every((m) => m == Cell.unknown), isTrue);
    expect(state.isSolved, isFalse);
  });

  testWidgets('tapping a square fills it, tapping again clears it',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final target = stateOf(tester).solution.indexOf(true);

    await tester.tap(cellAt(target));
    await tester.pumpAndSettle();
    expect(stateOf(tester).marks[target], Cell.filled);
    expect(sessionOf(tester).mistakes, 0);

    await tester.tap(cellAt(target));
    await tester.pumpAndSettle();
    expect(stateOf(tester).marks[target], Cell.unknown);
  });

  testWidgets('dragging across a row paints every square it crosses',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final size = stateOf(tester).size;
    const row = 0;

    final gesture =
        await tester.startGesture(tester.getCenter(cellAt(row * size)));
    await tester.pump();
    for (var c = 1; c < size; c++) {
      await gesture.moveTo(tester.getCenter(cellAt(row * size + c)));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    final after = stateOf(tester);
    final painted = [
      for (var c = 0; c < size; c++)
        if (after.marks[row * size + c] == Cell.filled) c,
    ];
    expect(
      painted.length,
      greaterThanOrEqualTo(3),
      reason: 'a drag across the row must paint the squares it crosses',
    );
  });

  testWidgets('a drag does not undo the square it started on', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final start = state.solution.indexOf(true);
    final startCol = start % state.size;
    final neighbour = startCol < state.size - 1 ? start + 1 : start - 1;

    final gesture = await tester.startGesture(tester.getCenter(cellAt(start)));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(cellAt(neighbour)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      stateOf(tester).marks[start],
      Cell.filled,
      reason: 'the square the drag began on must stay painted',
    );
  });

  testWidgets('a drag keeps doing one thing, it does not toggle each square',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final size = stateOf(tester).size;
    // Pre-fill one square in the middle of the run, then drag the whole row.
    // A drag that decided per square would clear that one on the way past.
    await tester.tap(cellAt(2));
    await tester.pumpAndSettle();
    expect(stateOf(tester).marks[2], Cell.filled);

    final gesture = await tester.startGesture(tester.getCenter(cellAt(0)));
    await tester.pump();
    for (var c = 1; c < size; c++) {
      await gesture.moveTo(tester.getCenter(cellAt(c)));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      stateOf(tester).marks[2],
      Cell.filled,
      reason: 'a fill drag fills; it must not clear what it passes over',
    );
  });

  testWidgets('cross mode marks crosses and never counts a mistake',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    await tester.tap(find.byIcon(Icons.square_rounded));
    await tester.pumpAndSettle();

    // Cross a square that IS part of the picture: still not a mistake, because
    // crosses are the player's own bookkeeping.
    final filled = stateOf(tester).solution.indexOf(true);
    await tester.tap(cellAt(filled));
    await tester.pumpAndSettle();

    expect(stateOf(tester).marks[filled], Cell.empty);
    expect(sessionOf(tester).mistakes, 0);
  });

  testWidgets('filling a square that is not in the picture is a mistake',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final blank = stateOf(tester).solution.indexOf(false);

    await tester.tap(cellAt(blank));
    await tester.pumpAndSettle();

    expect(stateOf(tester).marks[blank], Cell.filled);
    expect(sessionOf(tester).mistakes, 1);
  });

  testWidgets('filling every picture square completes the level',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final solution = stateOf(tester).solution;
    for (var i = 0; i < solution.length; i++) {
      if (!solution[i]) continue;
      if (stateOf(tester).marks[i] == Cell.filled) continue;
      await tester.tap(cellAt(i));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(stateOf(tester).isSolved, isTrue);
    expect(sessionOf(tester).isComplete, isTrue);
    expect(find.text('Solved'), findsOneWidget);
  });
}
