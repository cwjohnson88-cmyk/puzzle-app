import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/ladder.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// Shell-level behaviour driven through the real screens: the home grid, level
/// select, the play chrome, and settings. Sudoku stands in for "a ladder game"
/// and Jigsaw for "a free-play game", because the throwaway stubs these were
/// originally written against are no longer installed.
void main() {
  late AppDatabase db;
  late AppServices services;

  /// Real shipped manifests, read once and handed back on a microtask. Neither
  /// rootBundle nor async file I/O completes inside pumpAndSettle, so a level
  /// launch would simply hang.
  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };

  LadderModule sudoku() =>
      installedModules.firstWhere((m) => m.id == 'sudoku') as LadderModule;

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
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PuzzleApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> openSudokuLevelOne(WidgetTester tester) async {
    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  testWidgets('home lists all nine games and no leftover stubs',
      (tester) async {
    await pumpApp(tester);
    for (final name in [
      'Sudoku',
      'Nonogram',
      'Kakuro',
      'Minesweeper',
      'Cryptogram',
      'Word Search',
      'Jigsaw',
      'Connect Four',
      'Othello',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    expect(installedModules.length, 9);
    expect(find.text('Tap Count'), findsNothing);
    expect(find.text('Note Jar'), findsNothing);
  });

  testWidgets('every ladder game opens its level select', (tester) async {
    await pumpApp(tester);
    for (final module in installedModules.whereType<LadderModule>()) {
      await tester.tap(find.text(module.displayName));
      await tester.pumpAndSettle();
      // The first tier's first level is always open on a fresh install.
      expect(find.text('1'), findsWidgets, reason: module.id);
      expect(find.text(module.tiers.first.label), findsWidgets,
          reason: module.id);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('locked tiers explain themselves instead of just refusing',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Medium'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Reach 60% of Easy'), findsOneWidget);
    expect(find.textContaining('half weight'), findsOneWidget);
  });

  testWidgets('leaving mid-puzzle saves, and reopening resumes',
      (tester) async {
    await pumpApp(tester);
    await openSudokuLevelOne(tester);
    expect(find.text('Sudoku · Easy 1'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(await services.sessions.listFor('sudoku'), hasLength(1),
        reason: 'the session survives leaving the screen');

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Sudoku · Easy 1'), findsOneWidget);
  });

  testWidgets('hints are invisible until switched on', (tester) async {
    await pumpApp(tester);
    await openSudokuLevelOne(tester);
    expect(find.byIcon(Icons.lightbulb_outline), findsNothing);

    await services.settings.set(SettingsStore.kHintsEnabled, true);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lightbulb_outline), findsOneWidget);
    expect(find.text('3'), findsWidgets, reason: 'three hints per puzzle');
  });

  testWidgets('skipping is offered, explained, and unlocks the next level',
      (tester) async {
    await pumpApp(tester);
    await openSudokuLevelOne(tester);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip level'));
    await tester.pumpAndSettle();

    expect(find.textContaining('half weight'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    final levels = await services.unlock.levelStates(sudoku(), 'easy');
    expect(levels[0].status, LevelStatus.skipped);
    expect(levels[1].isPlayable, isTrue);
  });

  testWidgets('the free-play game shows a gallery, not a level ladder',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Jigsaw'));
    await tester.pumpAndSettle();

    expect(find.text('New puzzle'), findsOneWidget);
    expect(find.textContaining('Pick any picture'), findsOneWidget);
    // No tiers, because a FreePlayModule has none.
    expect(find.text('Easy'), findsNothing);
  });

  testWidgets('settings expose module-declared options and a per-game reset',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Hints enabled'), findsOneWidget);
    expect(find.text('Accent'), findsOneWidget);

    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();
    // 'Highlight duplicates' was retired (an invisible no-op under
    // red-means-wrong); the section still lists its real options and a reset.
    expect(find.text('Highlight duplicates'), findsNothing);
    expect(find.text('Show pencil marks'), findsOneWidget);
    expect(find.text('Highlight matching digits'), findsOneWidget);
    expect(find.text('Reset Sudoku progress'), findsOneWidget);
  });

  testWidgets('every installed module declares what the shell needs of it',
      (tester) async {
    await pumpApp(tester);
    final ids = <String>{};
    for (final module in installedModules) {
      expect(module.id, isNotEmpty);
      expect(ids.add(module.id), isTrue, reason: 'duplicate id ${module.id}');
      expect(module.displayName, isNotEmpty);
      expect(module.generatorVersion, greaterThan(0));

      if (module is LadderModule) {
        expect(module.tiers, isNotEmpty, reason: module.id);
        for (final tier in module.tiers) {
          expect(tier.levelCount, greaterThan(0), reason: module.id);
          expect(module.par(tier.id), greaterThan(Duration.zero));
        }
        // Every ladder game must ship a manifest covering every level.
        final manifest = await services.manifests.load(module);
        for (final tier in module.tiers) {
          expect(
            manifest.levelCountFor(tier.id),
            greaterThanOrEqualTo(tier.levelCount),
            reason: '${module.id}/${tier.id}',
          );
        }
      }
    }
  });
}
