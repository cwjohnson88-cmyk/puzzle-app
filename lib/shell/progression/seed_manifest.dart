/// Pure Dart on purpose: `tool/build_manifests.dart` writes the same structure
/// this file reads, so both sides cannot drift apart.
library;

import 'dart:convert';

import 'ladder.dart';

/// What the loader needs to check a manifest against. Both [LadderModule] and
/// [PuzzleGenerator] satisfy it, so the same validation runs on device and in
/// the build tool.
abstract class ManifestSubject {
  String get id;
  int get generatorVersion;
  List<Tier> get tiers;
}

class TierSeeds {
  final Duration par;
  final List<int> seeds;

  const TierSeeds({required this.par, required this.seeds});
}

/// A ladder game's build-time-verified seed list (§3.4). Levels do not derive
/// their seed from levelIndex; every seed in here was run through the module's
/// own `validate()` offline and confirmed to have exactly one solution.
class SeedManifest {
  final String gameId;
  final int generatorVersion;
  final Map<TierId, TierSeeds> tiers;

  const SeedManifest({
    required this.gameId,
    required this.generatorVersion,
    required this.tiers,
  });

  int seedFor(TierId tier, int levelIndex) {
    final t = tiers[tier];
    if (t == null) {
      throw ManifestException('$gameId: manifest has no tier "$tier"');
    }
    if (levelIndex < 0 || levelIndex >= t.seeds.length) {
      throw ManifestException(
        '$gameId/$tier: level $levelIndex is outside the manifest '
        '(${t.seeds.length} seeds)',
      );
    }
    return t.seeds[levelIndex];
  }

  Duration parFor(TierId tier) =>
      tiers[tier]?.par ?? (throw ManifestException('$gameId: no tier "$tier"'));

  int levelCountFor(TierId tier) => tiers[tier]?.seeds.length ?? 0;

  factory SeedManifest.fromJson(Map<String, dynamic> json) {
    final tiers = <TierId, TierSeeds>{};
    final rawTiers = json['tiers'] as Map<String, dynamic>? ?? const {};
    for (final entry in rawTiers.entries) {
      final t = entry.value as Map<String, dynamic>;
      tiers[entry.key] = TierSeeds(
        par: Duration(milliseconds: t['par_ms'] as int),
        seeds: (t['seeds'] as List).cast<int>(),
      );
    }
    return SeedManifest(
      gameId: json['gameId'] as String,
      generatorVersion: json['generatorVersion'] as int,
      tiers: tiers,
    );
  }

  Map<String, dynamic> toJson() => {
        'gameId': gameId,
        'generatorVersion': generatorVersion,
        'tiers': {
          for (final e in tiers.entries)
            e.key: {
              'par_ms': e.value.par.inMilliseconds,
              'seeds': e.value.seeds,
            },
        },
      };
}

class ManifestException implements Exception {
  final String message;
  ManifestException(this.message);
  @override
  String toString() => 'ManifestException: $message';
}

/// Loads and caches `assets/manifests/<gameId>.json`.
class SeedManifestLoader {
  final Map<String, SeedManifest> _cache = {};

  /// Injected rather than defaulted to `rootBundle`, so this file stays free of
  /// Flutter and tests can read from disk.
  final Future<String> Function(String path) readAsset;

  SeedManifestLoader({required this.readAsset});

  Future<SeedManifest> load(ManifestSubject module) async {
    final cached = _cache[module.id];
    if (cached != null) return cached;

    final String raw;
    try {
      raw = await readAsset('assets/manifests/${module.id}.json');
    } catch (_) {
      throw ManifestException(
        '${module.id}: no seed manifest asset. Run tool/build_manifests.dart.',
      );
    }

    final manifest =
        SeedManifest.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _validate(module, manifest);
    _cache[module.id] = manifest;
    return manifest;
  }

  /// §13 asks CI to fail when a shipped manifest's generatorVersion does not
  /// match its module. Checking again at load time makes the same mistake loud
  /// on a developer machine instead of silently serving stale puzzles.
  static void _validate(ManifestSubject module, SeedManifest manifest) {
    if (manifest.gameId != module.id) {
      throw ManifestException(
        'manifest gameId "${manifest.gameId}" != module id "${module.id}"',
      );
    }
    if (manifest.generatorVersion != module.generatorVersion) {
      throw ManifestException(
        '${module.id}: manifest is for generatorVersion '
        '${manifest.generatorVersion} but the module is at '
        '${module.generatorVersion}. Regenerate the manifest.',
      );
    }
    for (final tier in module.tiers) {
      final seeds = manifest.tiers[tier.id];
      if (seeds == null) {
        throw ManifestException('${module.id}: manifest missing "${tier.id}"');
      }
      if (seeds.seeds.length < tier.levelCount) {
        throw ManifestException(
          '${module.id}/${tier.id}: tier declares ${tier.levelCount} levels '
          'but the manifest only has ${seeds.seeds.length} verified seeds',
        );
      }
    }
  }

  void evict(String gameId) => _cache.remove(gameId);
}
