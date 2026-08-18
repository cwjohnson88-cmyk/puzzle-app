import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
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

/// Saving and reloading a game must lose nothing.
///
/// A field that `serialize` writes but `deserialize` never reads — or one the
/// board mutates and `serialize` never writes — silently throws away the
/// player's work the next time they open the app. Nothing checked this before,
/// and it cannot be checked by reading: it needs a real board, really mutated.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };
  final wordlists = {
    for (final n in ['words.txt', 'blocklist.txt'])
      'assets/wordlist/$n': File('assets/wordlist/$n').readAsStringSync(),
  };
  final corpus = File('assets/cryptogram_texts/texts.json').readAsStringSync();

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

  test('opening another level replaces the saved one, and saving still works',
      () async {
    // The sessions table allows ONE row per game that does not support
    // concurrent sessions, enforced by a unique index on concurrency_key —
    // but `saveSession` resolves conflicts on the primary key (id), not on
    // that index. So the invariant is held in exactly one place:
    // `LevelLauncher.launch` deletes the old session before creating a new
    // one. Nothing tested it. Break that and every autosave on the new level
    // throws `UNIQUE constraint failed: sessions.concurrency_key` — the
    // player's progress silently stops being written.
    final module = installedModules
        .whereType<LadderModule>()
        .firstWhere((m) => m.id == 'sudoku');
    expect(module.supportsConcurrentSessions, isFalse);

    final first = await LevelLauncher(services).launch(module, 'easy', 0);
    await services.sessions.save(module, first.session);

    final second = await LevelLauncher(services).launch(module, 'easy', 5);
    expect(second.session.sessionId, isNot(first.session.sessionId));

    // This is the call that used to blow up.
    await services.sessions.save(module, second.session);

    final rows = await services.sessions.listFor(module.id);
    expect(rows.length, 1, reason: 'exactly one saved game per exclusive game');
    expect(rows.single.levelIndex, 5);
  });

  for (final module in installedModules.whereType<LadderModule>()) {
    test('${module.id}: a played board survives save and reload intact',
        () async {
      // Snapshot an untouched board FIRST. Launching is not side-effect free:
      // for a game that allows only one session at a time, launching a level
      // deletes the previously saved one — so this has to happen before the
      // board under test exists, not after.
      final untouched = await LevelLauncher(services)
          .launch(module, module.tiers.first.id, 1);
      final untouchedJson = jsonEncode(module.serialize(untouched.session));

      final launched =
          await LevelLauncher(services).launch(module, module.tiers.first.id, 0);
      final session = launched.session;

      // Put real play into the board through the module's own API, so this is
      // a state a player could actually be in rather than a fresh grid.
      for (var i = 0; i < 6; i++) {
        if (module.applyHint(session) == null) break;
      }
      session.elapsed = const Duration(minutes: 3, seconds: 7);
      session.mistakes = 2;
      session.hintsUsed = 6;

      final first = module.serialize(session);

      // Guard against a vacuous pass: if the hints did nothing, `first` is a
      // fresh board and this test proves only that an empty grid round-trips.
      expect(jsonEncode(first), isNot(untouchedJson),
          reason: '${module.id}: the board was never actually played, so this '
              'test would pass on an empty grid');

      final identity = session.identityJson(first);

      final restored = module.deserialize(
        jsonDecode(jsonEncode(identity)) as Map<String, dynamic>,
      );
      final second = module.serialize(restored);

      expect(jsonEncode(second), jsonEncode(first),
          reason: '${module.id}: board state changed across a save/reload — '
              'a field is written but never read back, or vice versa');

      // The shell's own half has to survive too.
      expect(restored.elapsed, session.elapsed, reason: '${module.id}: elapsed');
      expect(restored.mistakes, session.mistakes,
          reason: '${module.id}: mistakes');
      expect(restored.hintsUsed, session.hintsUsed,
          reason: '${module.id}: hintsUsed');
      expect(restored.tier, session.tier);
      expect(restored.levelIndex, session.levelIndex);
      expect(restored.seed, session.seed);
      expect(module.isSolved(restored), module.isSolved(session),
          reason: '${module.id}: solved-ness changed across a reload');

      // And again through the real persistence layer, which is what actually
      // runs on the phone — the module round trip above never touches the
      // database, so a column that truncates would not show up in it.
      await services.sessions.save(module, session);
      final fromDb = await services.sessions
          .restoreLevel(module, session.tier!, session.levelIndex!);
      expect(fromDb.session, isNotNull,
          reason: '${module.id}: the saved level did not come back');
      expect(jsonEncode(module.serialize(fromDb.session!)), jsonEncode(first),
          reason: '${module.id}: the database lost part of the board');
      expect(fromDb.session!.elapsed, session.elapsed);
      expect(fromDb.session!.mistakes, session.mistakes);
    });
  }
}
