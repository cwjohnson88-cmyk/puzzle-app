import '../owner_unlock.dart';
import '../persistence/db.dart';
import '../registry/game_module.dart';
import 'ladder.dart';

/// Read-only view of §4's unlock rules. Writes go through ScoreService.
class UnlockService {
  final AppDatabase _db;

  UnlockService(this._db);

  /// Tier 1 is always open. Every later tier needs the previous tier at 60%
  /// weighted progress AND 30% actually completed.
  Future<bool> isTierUnlocked(LadderModule module, TierId tier) async {
    if (OwnerUnlock.enabled) return true;
    final index = module.tiers.indexWhere((t) => t.id == tier);
    if (index <= 0) return true;
    final prev = module.tiers[index - 1];
    final progress =
        await _db.tierProgress(module.id, prev.id, prev.levelCount);
    return UnlockRules.tierUnlockedBy(progress);
  }

  Future<Map<TierId, bool>> tierUnlocks(LadderModule module) async {
    final result = <TierId, bool>{};
    for (final tier in module.tiers) {
      result[tier.id] = await isTierUnlocked(module, tier.id);
    }
    return result;
  }

  /// Every level in a tier, including the ones with no stored row yet, with
  /// locked/unlocked resolved. Level 0 opens with the tier; level n opens when
  /// level n-1 is completed or skipped.
  Future<List<LevelProgress>> levelStates(
    LadderModule module,
    TierId tier,
  ) async {
    final declared = module.tierById(tier);
    final stored = {
      for (final l in await _db.levelsFor(module.id, tier)) l.levelIndex: l,
    };
    final tierOpen = await isTierUnlocked(module, tier);

    final out = <LevelProgress>[];
    var previousCleared = tierOpen;
    for (var i = 0; i < declared.levelCount; i++) {
      final row = stored[i];
      if (row != null) {
        // A stored row that says 'locked' is stale bookkeeping; recompute.
        // Creator builds treat every unplayed level as open.
        final LevelStatus status;
        if (row.status == LevelStatus.completed ||
            row.status == LevelStatus.skipped) {
          status = row.status;
        } else if (OwnerUnlock.enabled || previousCleared) {
          status = LevelStatus.unlocked;
        } else {
          status = LevelStatus.locked;
        }
        out.add(LevelProgress(
          tier: tier,
          levelIndex: i,
          status: status,
          stars: row.stars,
          bestTime: row.bestTime,
          generatorVersion: row.generatorVersion,
        ));
        previousCleared = status == LevelStatus.completed ||
            status == LevelStatus.skipped;
      } else {
        out.add(LevelProgress(
          tier: tier,
          levelIndex: i,
          status: (OwnerUnlock.enabled || previousCleared)
              ? LevelStatus.unlocked
              : LevelStatus.locked,
          stars: 0,
          bestTime: null,
          generatorVersion: module.generatorVersion,
        ));
        previousCleared = false;
      }
    }
    return out;
  }

  /// Fraction across every tier, for the home tile's progress bar.
  Future<double> overallCompletion(LadderModule module) async {
    var completed = 0;
    var total = 0;
    for (final tier in module.tiers) {
      final p = await _db.tierProgress(module.id, tier.id, tier.levelCount);
      completed += p.completed;
      total += tier.levelCount;
    }
    return total == 0 ? 0 : completed / total;
  }

  /// The next level worth opening: the first unlocked-but-unfinished level in
  /// the furthest unlocked tier that still has one, else the first tier.
  Future<({TierId tier, int levelIndex})?> nextPlayable(
    LadderModule module,
  ) async {
    for (final tier in module.tiers) {
      if (!await isTierUnlocked(module, tier.id)) break;
      final levels = await levelStates(module, tier.id);
      final next = levels.where((l) => l.status == LevelStatus.unlocked);
      if (next.isNotEmpty) {
        return (tier: tier.id, levelIndex: next.first.levelIndex);
      }
    }
    return null;
  }
}
