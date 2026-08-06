import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/notejar/notejar_module.dart';
import 'package:puzzle_app/games/tapcount/tapcount_generator.dart';
import 'package:puzzle_app/games/tapcount/tapcount_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/ladder.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/level_launcher.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// §12's Phase 1 acceptance test: "If it generates from a manifest, saves,
/// resumes, completes, unlocks the next level, records a run with a
/// generatorVersion, and survives a simulated version bump, the ladder
/// contract is proven." Plus NoteJar for the free-play path.
void main() {
  late AppDatabase db;
  late AppServices services;
  late TapCountModule tapcount;
  late NoteJarModule notejar;

  /// A module reporting a bumped generator version, without touching the
  /// manifest — exactly the §3.3 situation.
  late _BumpedTapCount bumped;

  String manifestJson(int version) => jsonEncode({
        'gameId': 'tapcount',
        'generatorVersion': version,
        'tiers': {
          'easy': {'par_ms': 15000, 'seeds': [11, 12, 13, 14, 15]},
          'medium': {'par_ms': 30000, 'seeds': [21, 22, 23, 24, 25]},
          'hard': {'par_ms': 60000, 'seeds': [31, 32, 33, 34, 35]},
        },
      });

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    tapcount = TapCountModule();
    notejar = NoteJarModule();
    bumped = _BumpedTapCount();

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
        readAsset: (_) async => manifestJson(TapCountGenerator.version),
      ),
    );
    for (final m in [tapcount, notejar, bumped]) {
      m.bindShell(services);
    }
  });

  tearDown(() => db.close());

  Future<GameSession> start(TierId tier, int level) async =>
      (await LevelLauncher(services).launch(tapcount, tier, level)).session;

  Future<void> win(
    TierId tier,
    int level, {
    Duration elapsed = const Duration(seconds: 5),
    int mistakes = 0,
    int hints = 0,
  }) async {
    final session = await start(tier, level);
    session.elapsed = elapsed;
    session.mistakes = mistakes;
    session.hintsUsed = hints;
    session.markComplete();
    await services.scores.completeLevel(module: tapcount, session: session);
  }

  group('ladder contract', () {
    test('generates from the manifest, not from levelIndex', () async {
      final session = await start('medium', 2);
      expect(session.seed, 23, reason: 'seeds[2] of the medium tier');
      expect(session.tier, 'medium');
      expect(session.levelIndex, 2);
      expect(session.generatorVersion, TapCountGenerator.version);
    });

    test('the same level always yields the same puzzle', () async {
      final a = await start('hard', 4);
      final targetA = (a.boardState as TapState).target;
      await services.sessions.delete(a.sessionId);

      final b = await start('hard', 4);
      expect((b.boardState as TapState).target, targetA);
    });

    test('saves and resumes mid-puzzle', () async {
      final session = await start('easy', 0);
      (session.boardState as TapState).taps = 2;
      session.recordMistake();
      session.elapsed = const Duration(seconds: 33);
      await services.sessions.save(tapcount, session);

      final resumed =
          await LevelLauncher(services).launch(tapcount, 'easy', 0);
      expect(resumed.resumed, isTrue);
      expect((resumed.session.boardState as TapState).taps, 2);
      expect(resumed.session.mistakes, 1);
      expect(resumed.session.elapsed, const Duration(seconds: 33));
      expect(resumed.session.sessionId, session.sessionId);
    });

    test('completing records a run stamped with the generator version',
        () async {
      await win('easy', 0, elapsed: const Duration(seconds: 7));

      expect(await db.countRuns('tapcount'), 1);
      final level = await db.levelFor('tapcount', 'easy', 0);
      expect(level!.status, LevelStatus.completed);
      expect(level.generatorVersion, TapCountGenerator.version);
      expect(level.bestTime, const Duration(seconds: 7));
      expect(level.stars, 3, reason: 'clean run inside the 15s par');
    });

    test('completing clears the saved session', () async {
      await win('easy', 0);
      expect(await services.sessions.listFor('tapcount'), isEmpty);
    });

    test('finishing a level unlocks the next one', () async {
      var levels = await services.unlock.levelStates(tapcount, 'easy');
      expect(levels[0].status, LevelStatus.unlocked);
      expect(levels[1].status, LevelStatus.locked);

      await win('easy', 0);

      levels = await services.unlock.levelStates(tapcount, 'easy');
      expect(levels[0].status, LevelStatus.completed);
      expect(levels[1].status, LevelStatus.unlocked);
      expect(levels[2].status, LevelStatus.locked);
    });

    test('only a better time replaces the best time', () async {
      await win('easy', 0, elapsed: const Duration(seconds: 9));
      await win('easy', 0, elapsed: const Duration(seconds: 20));
      expect(
        (await db.levelFor('tapcount', 'easy', 0))!.bestTime,
        const Duration(seconds: 9),
      );

      await win('easy', 0, elapsed: const Duration(seconds: 4));
      expect(
        (await db.levelFor('tapcount', 'easy', 0))!.bestTime,
        const Duration(seconds: 4),
      );
    });
  });

  group('tier unlock', () {
    test('needs 60% weighted and 30% completed', () async {
      expect(await services.unlock.isTierUnlocked(tapcount, 'easy'), isTrue);
      expect(await services.unlock.isTierUnlocked(tapcount, 'medium'), isFalse);

      await win('easy', 0);
      await win('easy', 1);
      expect(await services.unlock.isTierUnlocked(tapcount, 'medium'), isFalse,
          reason: '2/5 is 40%');

      await win('easy', 2);
      expect(await services.unlock.isTierUnlocked(tapcount, 'medium'), isTrue,
          reason: '3/5 is 60% weighted and 60% completed');
    });

    test('skipping alone cannot open a tier', () async {
      for (var i = 0; i < 5; i++) {
        await services.scores
            .skipLevel(module: tapcount, tier: 'easy', levelIndex: i);
      }
      // 5 skips = 50% weighted, 0% completed: past neither gate.
      expect(await services.unlock.isTierUnlocked(tapcount, 'medium'), isFalse);
    });

    test('skips count at half weight alongside wins', () async {
      await win('easy', 0);
      await win('easy', 1);
      await services.scores
          .skipLevel(module: tapcount, tier: 'easy', levelIndex: 2);
      await services.scores
          .skipLevel(module: tapcount, tier: 'easy', levelIndex: 3);
      // 2 + 0.5*2 = 3.0/5 = 60% weighted, 40% completed.
      expect(await services.unlock.isTierUnlocked(tapcount, 'medium'), isTrue);
    });

    test('a skipped level stays playable and converts on a later win',
        () async {
      await services.scores
          .skipLevel(module: tapcount, tier: 'easy', levelIndex: 0);
      var levels = await services.unlock.levelStates(tapcount, 'easy');
      expect(levels[0].status, LevelStatus.skipped);
      expect(levels[0].isPlayable, isTrue);
      expect(levels[1].status, LevelStatus.unlocked,
          reason: 'a skip still opens the next level');

      await win('easy', 0);
      levels = await services.unlock.levelStates(tapcount, 'easy');
      expect(levels[0].status, LevelStatus.completed);
    });

    test('a skip never sets a best time', () async {
      await services.scores.skipLevel(
        module: tapcount,
        tier: 'easy',
        levelIndex: 0,
        elapsed: const Duration(seconds: 3),
      );
      expect((await db.levelFor('tapcount', 'easy', 0))!.bestTime, isNull);
    });

    test('a later skip cannot demote a completed level', () async {
      await win('easy', 0);
      await services.scores
          .skipLevel(module: tapcount, tier: 'easy', levelIndex: 0);
      expect(
        (await db.levelFor('tapcount', 'easy', 0))!.status,
        LevelStatus.completed,
      );
    });
  });

  group('generator version bump (§3.3)', () {
    test('a saved session is discarded rather than resumed', () async {
      final session = await start('easy', 0);
      (session.boardState as TapState).taps = 3;
      await services.sessions.save(tapcount, session);

      final result = await services.sessions.restoreLevel(bumped, 'easy', 0);
      expect(result.session, isNull);
      expect(result.discardedForVersion, isTrue);
      expect(await services.sessions.listFor('tapcount'), isEmpty);
    });

    test('completion and unlock status carry over unconditionally', () async {
      await win('easy', 0);
      await win('easy', 1);
      await win('easy', 2);

      final levels = await services.unlock.levelStates(bumped, 'easy');
      expect(levels[0].status, LevelStatus.completed);
      expect(levels[3].status, LevelStatus.unlocked);
      expect(await services.unlock.isTierUnlocked(bumped, 'medium'), isTrue,
          reason: 'nobody gets re-locked by a generator change');
    });

    test('best times are not compared across versions', () async {
      await win('easy', 0, elapsed: const Duration(seconds: 5));

      // The old best is still on the row and still displayed...
      expect(
        (await db.levelFor('tapcount', 'easy', 0))!.bestTime,
        const Duration(seconds: 5),
      );
      // ...but the new version starts a fresh leaderboard for the level.
      final stats = await services.scores.statsFor(bumped);
      final easy = stats.firstWhere((s) => s.tier == 'easy');
      expect(easy.completed, 1);
      expect(easy.bestTime, isNull);
    });

    test('the manifest refuses to load against a bumped module', () async {
      expect(
        () => services.manifests.load(bumped),
        throwsA(isA<ManifestException>().having(
          (e) => e.message,
          'message',
          contains('Regenerate'),
        )),
      );
    });
  });

  group('free play (§3.5)', () {
    Future<GameSession> newNote(String label) async {
      final session = GameSession(
        sessionId: LevelLauncher.newSessionId('notejar'),
        gameId: 'notejar',
        generatorVersion: NoteJarModule.version,
        boardState: NoteState(label),
        label: label,
      );
      await services.sessions.save(notejar, session);
      return session;
    }

    test('holds several concurrent sessions', () async {
      await newNote('one');
      await newNote('two');
      await newNote('three');
      expect((await services.sessions.listFor('notejar')).length, 3);
      expect((await notejar.summarize()).sessionCount, 3);
    });

    test('each session restores its own board state', () async {
      final a = await newNote('alpha');
      final b = await newNote('beta');

      final ra = await services.sessions.restoreById(notejar, a.sessionId);
      final rb = await services.sessions.restoreById(notejar, b.sessionId);
      expect((ra.session!.boardState as NoteState).text, 'alpha');
      expect((rb.session!.boardState as NoteState).text, 'beta');
    });

    test('an exclusive module keeps only one session per game', () async {
      await start('easy', 0);
      await start('easy', 1);
      final rows = await services.sessions.listFor('tapcount');
      expect(rows.length, 1);
      expect(rows.single.levelIndex, 1);
    });

    test('deleting one note leaves the others', () async {
      final a = await newNote('keep');
      final b = await newNote('drop');
      await services.sessions.delete(b.sessionId);
      final rows = await services.sessions.listFor('notejar');
      expect(rows.single.id, a.sessionId);
    });
  });

  group('reset', () {
    test('clears one game and leaves the others alone', () async {
      await win('easy', 0);
      final note = GameSession(
        sessionId: 'n1',
        gameId: 'notejar',
        generatorVersion: NoteJarModule.version,
        boardState: NoteState('kept'),
      );
      await services.sessions.save(notejar, note);

      await db.resetGame('tapcount');

      expect(await db.countRuns('tapcount'), 0);
      expect(await db.levelFor('tapcount', 'easy', 0), isNull);
      expect((await services.sessions.listFor('notejar')).length, 1);
    });
  });
}

/// TapCount claiming a newer generator, with the manifest left untouched.
class _BumpedTapCount extends TapCountModule {
  @override
  int get generatorVersion => TapCountGenerator.version + 1;
}
