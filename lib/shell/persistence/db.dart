import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../progression/ladder.dart';
import '../scoring/run_record.dart';
import 'tables.dart';

part 'db.g.dart';

@DriftDatabase(
  tables: [Games, Progress, Runs, Sessions, JigsawMeta, SettingsRows],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
      : super(driftDatabase(
          name: 'puzzle_app',
          // Application-support, not documents: drift's default would drop a
          // bare puzzle_app.sqlite into the user's Documents folder on desktop.
          native: DriftNativeOptions(
            databaseDirectory: getApplicationSupportDirectory,
          ),
          // Both files are vendored into web/ from the drift package. §1
          // forbids fetching anything at runtime, so these must be served from
          // our own origin — never a CDN.
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ));

  /// Test/tool constructor, so `tool/build_manifests.dart` and unit tests can
  /// run against an in-memory database without Flutter bindings.
  AppDatabase.withExecutor(super.executor);

  @override
  int get schemaVersion => 1;

  // ---------------------------------------------------------------- games

  Future<void> touchGame(String gameId) => into(games).insert(
        GamesCompanion.insert(id: gameId, firstPlayedAt: DateTime.now()),
        mode: InsertMode.insertOrIgnore,
      );

  // ------------------------------------------------------------- progress

  Future<List<LevelProgress>> levelsFor(String gameId, TierId tier) async {
    final rows = await (select(progress)
          ..where((p) => p.gameId.equals(gameId) & p.tier.equals(tier))
          ..orderBy([(p) => OrderingTerm(expression: p.levelIndex)]))
        .get();
    return rows.map(_toLevelProgress).toList();
  }

  Future<LevelProgress?> levelFor(
    String gameId,
    TierId tier,
    int levelIndex,
  ) async {
    final row = await (select(progress)
          ..where((p) =>
              p.gameId.equals(gameId) &
              p.tier.equals(tier) &
              p.levelIndex.equals(levelIndex)))
        .getSingleOrNull();
    return row == null ? null : _toLevelProgress(row);
  }

  static LevelProgress _toLevelProgress(ProgressRow r) => LevelProgress(
        tier: r.tier,
        levelIndex: r.levelIndex,
        status: LevelStatus.parse(r.status),
        stars: r.stars,
        bestTime: r.bestMs == null ? null : Duration(milliseconds: r.bestMs!),
        generatorVersion: r.generatorVersion,
      );

  /// Records the outcome of a level. Completion is sticky: a later skip cannot
  /// demote a completed level, and a win converts a skip to a completion (§4).
  ///
  /// Best time and stars are only compared within the same generator version;
  /// a version change starts a fresh leaderboard for that level (§3.3).
  Future<void> recordLevelOutcome({
    required String gameId,
    required TierId tier,
    required int levelIndex,
    required LevelStatus status,
    required int stars,
    required int? elapsedMs,
    required int generatorVersion,
  }) async {
    final existing = await levelFor(gameId, tier, levelIndex);

    final newStatus = switch ((existing?.status, status)) {
      (LevelStatus.completed, LevelStatus.skipped) => LevelStatus.completed,
      _ => status,
    };

    final sameVersion = existing?.generatorVersion == generatorVersion;
    final priorBest = sameVersion ? existing?.bestTime?.inMilliseconds : null;
    final priorStars = sameVersion ? (existing?.stars ?? 0) : 0;

    final int? bestMs;
    if (priorBest == null) {
      bestMs = elapsedMs;
    } else if (elapsedMs == null) {
      bestMs = priorBest;
    } else {
      bestMs = elapsedMs < priorBest ? elapsedMs : priorBest;
    }

    await into(progress).insertOnConflictUpdate(
      ProgressCompanion.insert(
        gameId: gameId,
        tier: tier,
        levelIndex: levelIndex,
        status: newStatus.name,
        stars: Value(stars > priorStars ? stars : priorStars),
        bestMs: Value(bestMs),
        generatorVersion: generatorVersion,
      ),
    );
  }

  Future<TierProgress> tierProgress(
    String gameId,
    TierId tier,
    int levelCount,
  ) async {
    final rows = await levelsFor(gameId, tier);
    return TierProgress(
      tier: tier,
      levelCount: levelCount,
      completed:
          rows.where((r) => r.status == LevelStatus.completed).length,
      skipped: rows.where((r) => r.status == LevelStatus.skipped).length,
    );
  }

  // ----------------------------------------------------------------- runs

  Future<void> insertRun(RunRecord run) => into(runs).insert(
        RunsCompanion.insert(
          id: run.id,
          gameId: run.gameId,
          tier: run.tier,
          levelIndex: run.levelIndex,
          elapsedMs: run.elapsed.inMilliseconds,
          mistakes: run.mistakes,
          hintsUsed: run.hintsUsed,
          skipped: run.skipped,
          completedAt: run.completedAt,
          generatorVersion: run.generatorVersion,
        ),
      );

  Future<int> countRuns(String gameId) async {
    final c = countAll();
    final q = selectOnly(runs)
      ..addColumns([c])
      ..where(runs.gameId.equals(gameId));
    return (await q.getSingle()).read(c) ?? 0;
  }

  // ------------------------------------------------------------- sessions

  Future<void> saveSession(SessionsCompanion row) =>
      into(sessions).insertOnConflictUpdate(row);

  Future<SessionRow?> sessionById(String id) =>
      (select(sessions)..where((s) => s.id.equals(id))).getSingleOrNull();

  Future<List<SessionRow>> sessionsForGame(String gameId) =>
      (select(sessions)
            ..where((s) => s.gameId.equals(gameId))
            ..orderBy([
              (s) => OrderingTerm(
                    expression: s.updatedAt,
                    mode: OrderingMode.desc,
                  )
            ]))
          .get();

  Future<void> deleteSession(String id) async {
    await (delete(jigsawMeta)..where((m) => m.sessionId.equals(id))).go();
    await (delete(sessions)..where((s) => s.id.equals(id))).go();
  }

  // ------------------------------------------------------------- settings

  Future<Map<String, String>> allSettings() async {
    final rows = await select(settingsRows).get();
    return {for (final r in rows) r.key: r.valueJson};
  }

  Future<void> putSetting(String key, String valueJson) =>
      into(settingsRows).insertOnConflictUpdate(
        SettingsRowsCompanion.insert(key: key, valueJson: valueJson),
      );

  // ---------------------------------------------------------------- reset

  Future<void> resetGame(String gameId) => transaction(() async {
        final ids = await sessionsForGame(gameId);
        for (final s in ids) {
          await (delete(jigsawMeta)..where((m) => m.sessionId.equals(s.id)))
              .go();
        }
        await (delete(sessions)..where((s) => s.gameId.equals(gameId))).go();
        await (delete(runs)..where((r) => r.gameId.equals(gameId))).go();
        await (delete(progress)..where((p) => p.gameId.equals(gameId))).go();
      });
}
