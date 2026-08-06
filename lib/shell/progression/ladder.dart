/// Tier and level model shared by every ladder game.
library;

/// Stable tier key. Stored in the database and in seed manifests, so a value
/// must never change once shipped.
typedef TierId = String;

class Tier {
  final TierId id;
  final String label;
  final int levelCount;

  const Tier({required this.id, required this.label, required this.levelCount});
}

enum LevelStatus {
  locked,
  unlocked,
  completed,
  skipped;

  static LevelStatus parse(String v) =>
      LevelStatus.values.firstWhere((s) => s.name == v);
}

/// One level's stored state. [generatorVersion] is the version the level was
/// last written under, so §3.3's "don't compare times across versions" rule can
/// be enforced without a second lookup.
class LevelProgress {
  final TierId tier;
  final int levelIndex;
  final LevelStatus status;
  final int stars;
  final Duration? bestTime;
  final int generatorVersion;

  const LevelProgress({
    required this.tier,
    required this.levelIndex,
    required this.status,
    required this.stars,
    required this.bestTime,
    required this.generatorVersion,
  });

  bool get isPlayable => status != LevelStatus.locked;
}

/// Aggregate used by the unlock rules and by the home tile's progress bar.
class TierProgress {
  final TierId tier;
  final int levelCount;
  final int completed;
  final int skipped;

  const TierProgress({
    required this.tier,
    required this.levelCount,
    required this.completed,
    required this.skipped,
  });

  /// §4: skips count at half weight so a bad run of puzzles still advances a
  /// player, rather than walling them at a tier boundary.
  double get weightedFraction =>
      levelCount == 0 ? 0 : (completed + 0.5 * skipped) / levelCount;

  /// The floor that stops a tier being unlocked purely by skipping.
  double get completedFraction =>
      levelCount == 0 ? 0 : completed / levelCount;
}

/// Unlock thresholds from §4. Constants live here so the rule is stated once.
abstract final class UnlockRules {
  static const double weightedThreshold = 0.60;
  static const double completedFloor = 0.30;

  static bool tierUnlockedBy(TierProgress previous) =>
      previous.weightedFraction >= weightedThreshold &&
      previous.completedFraction >= completedFloor;
}
