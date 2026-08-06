/// Pure Dart — no Flutter imports. `tool/build_manifests.dart` runs this
/// directly under `dart run`; the widget layer wraps it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';

class TapPuzzle extends PuzzleData {
  final int target;
  final bool decoyOnLeft;

  const TapPuzzle({required this.target, required this.decoyOnLeft});
}

class TapState {
  final int target;
  final bool decoyOnLeft;
  int taps;

  TapState({
    required this.target,
    required this.decoyOnLeft,
    required this.taps,
  });
}

class TapCountGenerator extends PuzzleGenerator {
  /// Bump this — without regenerating assets/manifests/tapcount.json — to
  /// exercise §3.3: the manifest check should refuse to load, and a saved
  /// session should be discarded rather than resumed against different data.
  static const int version = 1;

  static const List<Tier> tierList = [
    Tier(id: 'easy', label: 'Easy', levelCount: 5),
    Tier(id: 'medium', label: 'Medium', levelCount: 5),
    Tier(id: 'hard', label: 'Hard', levelCount: 5),
  ];

  /// The band a puzzle's measured difficulty must fall in to belong to a tier.
  /// The manifest builder bins by this, not by which parameters produced the
  /// puzzle — that is the whole point of §13.
  static const Map<TierId, (int, int)> bands = {
    'easy': (3, 6),
    'medium': (7, 12),
    'hard': (13, 20),
  };

  static const Map<TierId, Duration> pars = {
    'easy': Duration(seconds: 15),
    'medium': Duration(seconds: 30),
    'hard': Duration(seconds: 60),
  };

  @override
  String get gameId => 'tapcount';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['easy']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['easy']!;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final band = difficultyBandFor(tier);
    final prng = Prng.stream(seed, generatorVersion, tier);
    final target = prng.nextIntRange(band.$1, band.$2);
    // A second draw from the same stream, so a PRNG regression that only
    // affects later values still shows up.
    final decoyOnLeft = prng.nextBool();
    return TapPuzzle(target: target, decoyOnLeft: decoyOnLeft);
  }

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as TapPuzzle;
    return ValidationResult(
      // Exactly one tap count finishes the level.
      uniqueSolution: p.target > 0,
      difficultyScore: p.target,
      hardestTechnique: 'counting',
    );
  }
}
