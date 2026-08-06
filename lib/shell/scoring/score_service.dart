import '../persistence/db.dart';
import '../progression/ladder.dart';
import '../registry/game_module.dart';
import 'run_record.dart';

/// §5's baseline star thresholds. Modules tune their own by overriding
/// [LadderModule.starsFor]; most should just call this.
///
/// Note the 2-star rule is an OR, exactly as §5 states it, which means one star
/// requires both more than two mistakes and more than one hint. Worth revisiting
/// when Sudoku is tuned, but the shell should not quietly diverge from the spec.
int defaultStarsFor(RunRecord run, Duration par) {
  if (run.skipped) return 0;
  if (run.mistakes == 0 && run.hintsUsed == 0 && run.elapsed <= par) return 3;
  if (run.mistakes <= 2 || run.hintsUsed <= 1) return 2;
  return 1;
}

class ScoreService {
  final AppDatabase _db;
  int _counter = 0;

  ScoreService(this._db);

  String _newId(String gameId) {
    _counter++;
    return '$gameId-${DateTime.now().microsecondsSinceEpoch}-$_counter';
  }

  /// Records a finished level and returns the run together with the stars that
  /// were actually stored, so the completion sheet never has to recompute them
  /// (and so a module that overrides [LadderModule.starsFor] is respected).
  Future<({RunRecord run, int stars})> completeLevel({
    required LadderModule module,
    required GameSession session,
  }) async {
    final run = RunRecord(
      id: _newId(module.id),
      gameId: module.id,
      tier: session.tier!,
      levelIndex: session.levelIndex!,
      generatorVersion: session.generatorVersion,
      elapsed: session.elapsed,
      mistakes: session.mistakes,
      hintsUsed: session.hintsUsed,
      skipped: false,
      completedAt: DateTime.now(),
    );

    final stars = module.starsFor(run);

    await _db.touchGame(module.id);
    await _db.insertRun(run);
    await _db.recordLevelOutcome(
      gameId: module.id,
      tier: run.tier,
      levelIndex: run.levelIndex,
      status: LevelStatus.completed,
      stars: stars,
      elapsedMs: run.elapsed.inMilliseconds,
      generatorVersion: run.generatorVersion,
    );
    await _db.deleteSession(session.sessionId);
    return (run: run, stars: stars);
  }

  /// §4: no hard lock. A skipped level stays replayable and converts to
  /// completed on a later win.
  Future<void> skipLevel({
    required LadderModule module,
    required TierId tier,
    required int levelIndex,
    Duration elapsed = Duration.zero,
    String? sessionId,
  }) async {
    final run = RunRecord(
      id: _newId(module.id),
      gameId: module.id,
      tier: tier,
      levelIndex: levelIndex,
      generatorVersion: module.generatorVersion,
      elapsed: elapsed,
      mistakes: 0,
      hintsUsed: 0,
      skipped: true,
      completedAt: DateTime.now(),
    );

    await _db.touchGame(module.id);
    await _db.insertRun(run);
    await _db.recordLevelOutcome(
      gameId: module.id,
      tier: tier,
      levelIndex: levelIndex,
      status: LevelStatus.skipped,
      stars: 0,
      // A skip must never set a best time.
      elapsedMs: null,
      generatorVersion: module.generatorVersion,
    );
    if (sessionId != null) await _db.deleteSession(sessionId);
  }

  Future<List<GameStats>> statsFor(LadderModule module) async {
    final out = <GameStats>[];
    for (final tier in module.tiers) {
      final levels = await _db.levelsFor(module.id, tier.id);
      final completed =
          levels.where((l) => l.status == LevelStatus.completed).toList();

      // Best time is only meaningful within the current generator version
      // (§3.3): older rows describe a different puzzle.
      final current = completed
          .where((l) => l.generatorVersion == module.generatorVersion)
          .map((l) => l.bestTime)
          .whereType<Duration>();

      out.add(GameStats(
        gameId: module.id,
        tier: tier.id,
        levelCount: tier.levelCount,
        completed: completed.length,
        skipped:
            levels.where((l) => l.status == LevelStatus.skipped).length,
        bestTime: current.isEmpty
            ? null
            : current.reduce((a, b) => a < b ? a : b),
        totalStars: levels.fold(0, (sum, l) => sum + l.stars),
      ));
    }
    return out;
  }
}
