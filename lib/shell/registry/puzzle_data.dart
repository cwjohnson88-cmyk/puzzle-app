/// Pure-Dart half of the module contract: no Flutter imports, so
/// `tool/build_manifests.dart` can run generators and solvers under plain
/// `dart run` without a Flutter engine.
library;

/// Module-owned generated puzzle. The shell never inspects it.
abstract class PuzzleData {
  const PuzzleData();
}

class ValidationResult {
  final bool uniqueSolution;

  /// Module-defined scale. Only meaningful relative to the same module.
  final int difficultyScore;
  final String hardestTechnique;

  const ValidationResult({
    required this.uniqueSolution,
    required this.difficultyScore,
    required this.hardestTechnique,
  });
}
