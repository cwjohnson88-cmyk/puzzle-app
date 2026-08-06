import '../progression/ladder.dart';

/// One completed or abandoned run. Written once, never updated.
class RunRecord {
  final String id;
  final String gameId;
  final TierId tier;
  final int levelIndex;
  final int generatorVersion;
  final Duration elapsed;
  final int mistakes;
  final int hintsUsed;
  final bool skipped;
  final DateTime completedAt;

  const RunRecord({
    required this.id,
    required this.gameId,
    required this.tier,
    required this.levelIndex,
    required this.generatorVersion,
    required this.elapsed,
    required this.mistakes,
    required this.hintsUsed,
    required this.skipped,
    required this.completedAt,
  });
}

/// Per-tier summary for the stats table.
class GameStats {
  final String gameId;
  final TierId tier;
  final int levelCount;
  final int completed;
  final int skipped;
  final Duration? bestTime;
  final int totalStars;

  const GameStats({
    required this.gameId,
    required this.tier,
    required this.levelCount,
    required this.completed,
    required this.skipped,
    required this.bestTime,
    required this.totalStars,
  });

  double get completionFraction =>
      levelCount == 0 ? 0 : completed / levelCount;
}
