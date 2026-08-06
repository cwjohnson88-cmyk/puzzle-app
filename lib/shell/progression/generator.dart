import '../registry/puzzle_data.dart';
import 'ladder.dart';

/// The part of a ladder game that `tool/build_manifests.dart` needs, with no
/// Flutter dependency: generation, validation, tier shape and par.
///
/// Each ladder module owns one of these and delegates to it, so the generator
/// and its solver are the same code at build time and at runtime — §9 requires
/// the solver twice over (`validate()` offline, `applyHint()` on device) and
/// two copies would drift.
abstract class PuzzleGenerator {
  String get gameId;
  int get generatorVersion;

  /// Ordered easiest to hardest. Mirrors LadderModule.tiers.
  List<Tier> get tiers;

  Duration par(TierId tier);

  /// Same (tier, seed, generatorVersion) must always produce the identical
  /// puzzle, on every platform, forever.
  Future<PuzzleData> generate(TierId tier, int seed);

  /// Build-time only. Confirms exactly one solution and reports difficulty so
  /// seeds can be binned into the tier they actually belong in.
  Future<ValidationResult> validate(PuzzleData puzzle);

  /// Inclusive difficulty band a puzzle must score in to belong to [tier].
  /// Used by the manifest builder to bin by measured difficulty rather than by
  /// trusting the parameters that produced the puzzle (§13).
  (int min, int max) difficultyBandFor(TierId tier);
}
