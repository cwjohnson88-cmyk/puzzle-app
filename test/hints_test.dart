import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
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
import 'package:puzzle_app/shell/session/level_launcher.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// What a hint is allowed to do, in every game.
///
/// Hints are rationed and cost the player a star, and until now nothing checked
/// that one actually helps. The contract is narrow and worth stating: a hint
/// makes real progress, it never puts something WRONG on the board, and asking
/// repeatedly finishes the puzzle rather than looping.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };
  final wordlists = {
    for (final name in ['words.txt', 'blocklist.txt'])
      'assets/wordlist/$name': File('assets/wordlist/$name').readAsStringSync(),
  };
  final corpus =
      File('assets/cryptogram_texts/texts.json').readAsStringSync();

  setUp(() async {
    WordSearchModule.debugAssetReader = (p) async => wordlists[p]!;
    CryptogramModule.debugAssetReader = (_) async => corpus;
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
        readAsset: (p) async => manifests[p] ?? (throw StateError('no $p')),
      ),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
  });

  tearDown(() {
    WordSearchModule.debugAssetReader = null;
    CryptogramModule.debugAssetReader = null;
    return db.close();
  });

  test('a hint that finishes the puzzle completes the level', () async {
    // The case nothing used to catch: the boards call markComplete from their
    // own input paths, and a hint does not go through one.
    final module =
        installedModules.whereType<LadderModule>().firstWhere((m) => m.id == 'sudoku');
    final launched =
        await LevelLauncher(services).launch(module, module.tiers.first.id, 0);
    final session = launched.session;

    // Hand-solve everything except one square, then spend a hint on it.
    final state = session.boardState as SudokuState;
    var last = -1;
    for (var i = 0; i < 81; i++) {
      if (state.givens[i] != 0) continue;
      if (last < 0) {
        last = i;
        continue;
      }
      state.values[i] = state.solution[i];
    }
    expect(last, isNot(-1));
    expect(session.isComplete, isFalse);

    // Hints are off by default (§9), which is itself worth stating: the
    // service refuses politely rather than throwing.
    expect(services.hints.use(module, session), isNull,
        reason: 'hints are opt-in');
    await services.settings.set(SettingsStore.kHintsEnabled, true);

    final result = services.hints.use(module, session);
    expect(result, isNotNull);
    expect(state.isSolved, isTrue, reason: 'the hint filled the last square');
    expect(session.isComplete, isTrue,
        reason: 'and the level has to register as finished');
  });

  for (final module in installedModules.whereType<LadderModule>()) {
    test('${module.id}: hints make progress and never introduce a mistake',
        () async {
      final launched =
          await LevelLauncher(services).launch(module, module.tiers.first.id, 0);
      final session = launched.session;

      final first = module.applyHint(session);
      expect(first, isNotNull,
          reason: '${module.id}: a fresh board must have something to reveal');
      expect(first!.description.trim(), isNotEmpty,
          reason: '${module.id}: a hint has to say what it did');

      // Keep asking. Every game here is finite, so this must terminate. A
      // hint that returns a cheerful message and changes nothing would look
      // like success to a loop that only watches the return value, so compare
      // the board itself each time.
      var guard = 0;
      var applied = 1;
      while (!session.isComplete && guard++ < 2000) {
        final before = module.serialize(session).toString();
        if (module.applyHint(session) == null) break;
        expect(module.serialize(session).toString(), isNot(before),
            reason: '${module.id}: hint $applied claimed to do something and '
                'left the board exactly as it was');
        applied++;
      }

      expect(guard, lessThan(2000), reason: '${module.id}: hints looped');
      expect(session.mistakes, 0,
          reason: '${module.id}: a hint put something wrong on the board');
      // Hints alone must be able to finish a board — otherwise a player who
      // spends them all is left stuck with nothing to show for it. Word Search
      // is the documented exception: its hint reveals a word's FIRST LETTER,
      // never the word, so it can only ever point.
      //
      // Note this loop calls applyHint directly rather than going through
      // HintService, so `session.isComplete` is not the thing to check here —
      // the board's own view is. The service path has its own test above.
      if (module.id != 'wordsearch') {
        expect(module.isSolved(session), isTrue,
            reason: '${module.id}: hints ran out before the puzzle was done');
      }
    });
  }
}
