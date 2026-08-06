import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_board.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_module.dart';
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

/// Drives the Word Search board: tracing words with a drag, which is the only
/// way to play it and had never been exercised.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };

  /// Warms rootBundle's string cache before any test runs.
  ///
  /// The module reads its word list through rootBundle. In a widget test the
  /// first such load takes seconds to settle, and pumpAndSettle does not wait
  /// for it, so opening a level appeared to hang. Once the bundle has the
  /// string cached the future resolves on a microtask, which pumpAndSettle
  /// handles. The app itself has a real event loop and never sees this.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final binding = TestWidgetsFlutterBinding.instance;
    await binding.runAsync(() async {
      await rootBundle.loadString('assets/wordlist/words.txt');
      await rootBundle.loadString('assets/wordlist/blocklist.txt');
    });
  });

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
    await tester.tap(find.text('Word Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    // Generating a grid waits on the word list. Give any real async a chance to
    // finish before deciding the board is not there.
    for (var i = 0; i < 20 && find.byType(WordSearchBoard).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }
  }

  WordSearchState stateOf(WidgetTester tester) =>
      tester.widget<WordSearchBoard>(find.byType(WordSearchBoard))
          .session
          .boardState as WordSearchState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<WordSearchBoard>(find.byType(WordSearchBoard)).session;

  Finder cellAt(int i) => find.byKey(ValueKey('ws-cell-$i'));

  /// Traces the cells of a placement with a single drag.
  Future<void> traceWord(WidgetTester tester, List<int> cells) async {
    final gesture = await tester.startGesture(tester.getCenter(cellAt(cells.first)));
    await tester.pump();
    for (final c in cells.skip(1)) {
      await gesture.moveTo(tester.getCenter(cellAt(c)));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('opens a real grid with its word list', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    expect(state.size, 9);
    expect(state.placements, isNotEmpty);
    expect(state.found, isEmpty);
    // Every word is listed for the player to hunt.
    for (final p in state.placements) {
      expect(find.text(p.word), findsOneWidget, reason: p.word);
    }
  });

  testWidgets('tracing a word finds it', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final placement = state.placements.first;
    await traceWord(tester, placement.cells(state.size));

    expect(stateOf(tester).found, contains(0));
    expect(sessionOf(tester).mistakes, 0);
  });

  testWidgets('tracing a word backwards finds it too', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final placement = state.placements.first;
    await traceWord(
      tester,
      placement.cells(state.size).reversed.toList(),
    );

    expect(
      stateOf(tester).found,
      contains(0),
      reason: 'reading a word the other way is still finding it',
    );
  });

  testWidgets('a drag over nothing costs the player nothing', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    // Sweep the top row, which is how people search.
    await traceWord(tester, [for (var c = 0; c < state.size; c++) c]);

    final after = stateOf(tester);
    expect(after.selection, isEmpty, reason: 'the selection is released');
    expect(sessionOf(tester).mistakes, 0,
        reason: 'sweeping the grid to look is how the game is played');
  });

  testWidgets('a wobbly drag still snaps to a straight run', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final placement = state.placements.firstWhere(
      (p) => p.word.length >= 4,
      orElse: () => state.placements.first,
    );
    final cells = placement.cells(state.size);
    final index = state.placements.indexOf(placement);

    // Aim at the last cell but wander off the line on the way, the way a finger
    // actually moves.
    final gesture =
        await tester.startGesture(tester.getCenter(cellAt(cells.first)));
    await tester.pump();
    final mid = tester.getCenter(cellAt(cells[cells.length ~/ 2]));
    await gesture.moveTo(mid + const Offset(3, 5));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(cellAt(cells.last)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(stateOf(tester).found, contains(index));
  });

  testWidgets('finding every word completes the level', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    for (final placement in state.placements) {
      await traceWord(tester, placement.cells(state.size));
    }

    expect(stateOf(tester).isSolved, isTrue);
    expect(sessionOf(tester).isComplete, isTrue);
    expect(find.text('Solved'), findsOneWidget);
  });
}
