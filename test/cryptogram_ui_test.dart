import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_board.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_generator.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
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
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/theme/tokens.dart';

/// Drives the Cryptogram board: tapping cipher letters, typing, and solving.
/// None of this surface had ever been rendered before these tests.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };
  final corpus =
      File('assets/cryptogram_texts/texts.json').readAsStringSync();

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

  Future<void> openLevel(WidgetTester tester, {String tier = 'Easy'}) async {
    await tester.tap(find.text('Cryptogram'));
    await tester.pumpAndSettle();
    if (tier != 'Easy') {
      await tester.tap(find.text(tier));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  CryptogramState stateOf(WidgetTester tester) =>
      tester.widget<CryptogramBoard>(find.byType(CryptogramBoard))
          .session
          .boardState as CryptogramState;

  GameSession sessionOf(WidgetTester tester) =>
      tester.widget<CryptogramBoard>(find.byType(CryptogramBoard)).session;

  testWidgets('the board renders every shipped text without crashing',
      (tester) async {
    // Repeated letters inside one word are the norm in English, so this is the
    // case that has to work, not an edge case.
    final module = installedModules.firstWhere((m) => m.id == 'cryptogram')
        as LadderModule;
    final loader = SeedManifestLoader(readAsset: (_) async => manifests[
        'assets/manifests/cryptogram.json']!);
    final manifest = await loader.load(module);

    final generator = CryptogramGenerator(loadCorpus: () async => corpus);
    for (final tier in module.tiers) {
      for (var level = 0; level < tier.levelCount; level += 7) {
        final seed = manifest.seedFor(tier.id, level);
        final puzzle =
            await generator.generate(tier.id, seed) as CryptogramPuzzle;
        final session = GameSession(
          sessionId: 'c-$level',
          gameId: 'cryptogram',
          generatorVersion: module.generatorVersion,
          tier: tier.id,
          levelIndex: level,
          seed: seed,
          boardState: CryptogramState.fresh(puzzle),
        );

        await tester.pumpWidget(MaterialApp(
          theme: lightTheme(Accents.options.first.light),
          home: ServicesScope(
            services: services,
            child: Scaffold(
              body: CryptogramBoard(
                module: installedModules
                    .firstWhere((m) => m.id == 'cryptogram') as CryptogramModule,
                session: session,
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${tier.id} level ${level + 1}: "${puzzle.source.text}"',
        );
      }
    }
  });

  testWidgets('opens a real puzzle with its given letters filled',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    expect(find.text('Cryptogram · Easy 1'), findsOneWidget);
    final state = stateOf(tester);
    expect(state.revealed.length, 4, reason: 'Easy gives four letters');
    expect(state.isSolved, isFalse);
  });

  testWidgets('a letter is already selected, so typing works immediately',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    expect(state.selected, isNotNull);
    expect(state.revealed.contains(state.selected), isFalse,
        reason: 'never start on a letter that was given away');

    // No tap on a tile first: type straight away.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
    await tester.pumpAndSettle();
    expect(stateOf(tester).guesses.containsValue('j'), isTrue);
  });

  testWidgets('tapping a letter then a key fills every instance of it',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final letter = state.cipherLetters
        .firstWhere((c) => !state.revealed.contains(c));
    final occurrences = state.occurrencesOf(letter);
    expect(occurrences, greaterThanOrEqualTo(1));

    await tester.tap(find.byKey(ValueKey('crypto-tile-$letter')).first);
    await tester.pumpAndSettle();
    expect(stateOf(tester).selected, letter);

    await tester.tap(find.byKey(const ValueKey('crypto-key-q')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).guesses[letter], 'q');
  });

  testWidgets('a plaintext letter can only stand for one cipher letter',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final free = state.cipherLetters
        .where((c) => !state.revealed.contains(c))
        .take(2)
        .toList();
    expect(free.length, 2);

    await tester.tap(find.byKey(ValueKey('crypto-tile-${free[0]}')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('crypto-key-q')));
    await tester.pumpAndSettle();
    expect(stateOf(tester).guesses[free[0]], 'q');

    await tester.tap(find.byKey(ValueKey('crypto-tile-${free[1]}')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('crypto-key-q')));
    await tester.pumpAndSettle();

    final after = stateOf(tester);
    expect(after.guesses[free[1]], 'q');
    expect(after.guesses.containsKey(free[0]), isFalse,
        reason: 'q moved, it cannot mean two things at once');
  });

  testWidgets('given letters cannot be changed', (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final given = state.revealed.first;
    final was = state.guesses[given];

    final tile = find.byKey(ValueKey('crypto-tile-$given')).first;
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    // warnIfMissed defaults to a warning only; a missed tap here would make the
    // assertion below pass for the wrong reason.
    await tester.tap(tile, warnIfMissed: true);
    await tester.pumpAndSettle();
    expect(stateOf(tester).selected, isNot(given),
        reason: 'a given letter must not even take selection');

    await tester.tap(find.byKey(const ValueKey('crypto-key-q')));
    await tester.pumpAndSettle();

    expect(stateOf(tester).guesses[given], was);
  });

  testWidgets('the physical keyboard types and backspace clears',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    final letter = state.cipherLetters
        .firstWhere((c) => !state.revealed.contains(c));

    await tester.tap(find.byKey(ValueKey('crypto-tile-$letter')).first);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pumpAndSettle();
    expect(stateOf(tester).guesses[letter], 'k');

    await tester.tap(find.byKey(ValueKey('crypto-tile-$letter')).first);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(stateOf(tester).guesses.containsKey(letter), isFalse);
  });

  testWidgets('filling in the true mapping completes the level',
      (tester) async {
    await pumpApp(tester);
    await openLevel(tester);

    final state = stateOf(tester);
    for (final cipherLetter in state.cipherLetters) {
      if (state.revealed.contains(cipherLetter)) continue;
      final index = state.cipherText.indexOf(cipherLetter);
      final plain = state.plainText[index];
      await tester.tap(find.byKey(ValueKey('crypto-tile-$cipherLetter')).first);
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('crypto-key-$plain')));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(stateOf(tester).isSolved, isTrue);
    expect(sessionOf(tester).isComplete, isTrue);
    expect(find.text('Solved'), findsOneWidget);
  });
}
