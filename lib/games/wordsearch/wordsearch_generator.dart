/// Pure Dart — no Flutter imports, so `tool/build_manifests.dart` can run it.
library;

import '../../shell/progression/generator.dart';
import '../../shell/progression/ladder.dart';
import '../../shell/registry/puzzle_data.dart';
import '../../shell/util/prng.dart';

/// The eight straight lines a word may run along.
enum GridDirection {
  east(1, 0),
  south(0, 1),
  southEast(1, 1),
  northEast(1, -1),
  west(-1, 0),
  north(0, -1),
  northWest(-1, -1),
  southWest(-1, 1);

  final int dx;
  final int dy;

  const GridDirection(this.dx, this.dy);

  bool get isDiagonal => dx != 0 && dy != 0;

  /// The four "reversed" directions, in the sense a player means it: right to
  /// left, or bottom to top.
  bool get isReversed => dx < 0 || (dx == 0 && dy < 0);
}

/// The bundled word list, indexed for placement. §13: ENABLE-validated,
/// 3–12 letters, no proper nouns, profanity removed.
class WordBank {
  final List<String> words;
  final Map<int, List<String>> byLength;

  /// Checked against filler runs so a grid can never accidentally spell one.
  final Set<String> blocked;

  WordBank._(this.words, this.byLength, this.blocked);

  factory WordBank.parse(String wordsRaw, String blockedRaw) {
    final words = <String>[];
    for (final line in wordsRaw.split('\n')) {
      final w = line.trim();
      if (w.isNotEmpty) words.add(w);
    }
    words.sort(); // stable order in, stable puzzles out

    final byLength = <int, List<String>>{};
    for (final w in words) {
      (byLength[w.length] ??= []).add(w);
    }

    final blocked = <String>{};
    for (final line in blockedRaw.split('\n')) {
      final w = line.trim();
      if (w.length >= 3) blocked.add(w);
    }

    return WordBank._(words, byLength, blocked);
  }

  List<String> ofLength(int min, int max) => [
        for (var n = min; n <= max; n++) ...?byLength[n],
      ];
}

class Placement {
  final String word;
  final int row;
  final int col;
  final GridDirection direction;

  const Placement({
    required this.word,
    required this.row,
    required this.col,
    required this.direction,
  });

  /// Every cell index the word occupies, in reading order.
  List<int> cells(int size) => [
        for (var i = 0; i < word.length; i++)
          (row + direction.dy * i) * size + (col + direction.dx * i),
      ];
}

class WordSearchPuzzle extends PuzzleData {
  final int size;

  /// size*size letters, row-major.
  final List<String> grid;
  final List<Placement> placements;

  const WordSearchPuzzle({
    required this.size,
    required this.grid,
    required this.placements,
  });

  List<String> get words => [for (final p in placements) p.word];
}

class WordSearchState {
  final int size;
  final List<String> grid;
  final List<Placement> placements;

  /// Words the player has found, by index into [placements].
  final Set<int> found;

  /// Cells revealed by a hint (§9: one word's first letter).
  final Set<int> hinted;

  /// Live drag, as cell indices. Not persisted.
  List<int> selection;

  WordSearchState({
    required this.size,
    required this.grid,
    required this.placements,
    required this.found,
    Set<int>? hinted,
    this.selection = const [],
  }) : hinted = hinted ?? <int>{};

  factory WordSearchState.fresh(WordSearchPuzzle p) => WordSearchState(
        size: p.size,
        grid: p.grid,
        placements: p.placements,
        found: <int>{},
      );

  bool get isSolved => found.length == placements.length;

  Set<int> get foundCells => {
        for (final i in found) ...placements[i].cells(size),
      };
}

class WordSearchGenerator extends PuzzleGenerator {
  /// Bump on ANY change to generation or encoding, then rebuild the manifest.
  static const int version = 1;

  static const List<Tier> tierList = [
    Tier(id: 'easy', label: 'Easy', levelCount: 50),
    Tier(id: 'medium', label: 'Medium', levelCount: 50),
    Tier(id: 'hard', label: 'Hard', levelCount: 50),
    Tier(id: 'expert', label: 'Expert', levelCount: 50),
  ];

  static const Map<
      TierId,
      ({
        int size,
        int wordCount,
        int minLen,
        int maxLen,
        bool diagonals,
        bool reversed,
      })> configs = {
    'easy': (
      size: 9,
      wordCount: 7,
      minLen: 3,
      maxLen: 6,
      diagonals: false,
      reversed: false
    ),
    'medium': (
      size: 12,
      wordCount: 10,
      minLen: 4,
      maxLen: 8,
      diagonals: true,
      reversed: false
    ),
    'hard': (
      size: 15,
      wordCount: 13,
      minLen: 4,
      maxLen: 10,
      diagonals: true,
      reversed: true
    ),
    'expert': (
      size: 18,
      wordCount: 16,
      minLen: 5,
      maxLen: 12,
      diagonals: true,
      reversed: true
    ),
  };

  /// Calibrated from the measured distribution (tool/calibrate_wordsearch.dart).
  static const Map<TierId, (int, int)> bands = {
    'easy': (0, 159),
    'medium': (160, 289),
    'hard': (290, 459),
    'expert': (460, 1000000),
  };

  static const Map<TierId, Duration> pars = {
    'easy': Duration(minutes: 2),
    'medium': Duration(minutes: 4),
    'hard': Duration(minutes: 7),
    'expert': Duration(minutes: 11),
  };

  /// The bank is injected rather than read here, because this file must not
  /// import dart:io (the web build) or Flutter (the build tool).
  final Future<WordBank> Function() loadBank;
  WordBank? _bank;

  WordSearchGenerator({required this.loadBank});

  Future<WordBank> bank() async => _bank ??= await loadBank();

  @override
  String get gameId => 'wordsearch';

  @override
  int get generatorVersion => version;

  @override
  List<Tier> get tiers => tierList;

  @override
  Duration par(TierId tier) => pars[tier] ?? pars['easy']!;

  @override
  (int, int) difficultyBandFor(TierId tier) => bands[tier] ?? bands['easy']!;

  static List<GridDirection> directionsFor(bool diagonals, bool reversed) => [
        for (final d in GridDirection.values)
          if ((diagonals || !d.isDiagonal) && (reversed || !d.isReversed)) d,
      ];

  @override
  Future<PuzzleData> generate(TierId tier, int seed) async {
    final config = configs[tier] ?? configs['easy']!;
    final words = (await bank()).ofLength(config.minLen, config.maxLen);
    final prng = Prng.stream(seed, generatorVersion, tier);
    final directions = directionsFor(config.diagonals, config.reversed);

    // Long words first: they are the hardest to place, and placing them into an
    // empty grid rather than a crowded one is what keeps the retry count sane.
    final chosen = <String>[];
    final used = <String>{};
    var guard = 0;
    while (chosen.length < config.wordCount && guard < 4000) {
      guard++;
      final w = words[prng.nextInt(words.length)];
      if (!used.add(w)) continue;
      chosen.add(w);
    }
    chosen.sort((a, b) => b.length.compareTo(a.length));

    final size = config.size;
    final grid = List<String>.filled(size * size, '');
    final placements = <Placement>[];

    for (final word in chosen) {
      final placement = _tryPlace(prng, grid, size, word, directions);
      if (placement != null) placements.add(placement);
    }

    // Filler.
    //
    // Random letters in an 18x18 grid produce a few thousand three-letter runs,
    // so one of them landing on a blocked word is not unlikely — measured, it
    // sank four out of five Expert grids. Throwing the whole puzzle away for
    // that is wasteful when the placements were fine and only the blanks were
    // at fault, so re-roll just the filler. Still fully deterministic: every
    // attempt comes off the same seeded stream.
    const alphabet = 'abcdefghijklmnopqrstuvwxyz';
    final blanks = [
      for (var i = 0; i < grid.length; i++)
        if (grid[i].isEmpty) i,
    ];
    final blocked = (await bank()).blocked;

    List<String>? fallback;
    for (var attempt = 0; attempt < 40; attempt++) {
      final trial = List<String>.from(grid);
      for (final i in blanks) {
        trial[i] = alphabet[prng.nextInt(26)];
      }
      final candidate =
          WordSearchPuzzle(size: size, grid: trial, placements: placements);
      if (problemWith(candidate, blocked) == null) return candidate;
      fallback ??= trial;
    }

    // Nothing clean after 40 tries. Return the first attempt anyway and let
    // validate() reject the seed — silently shipping a dirty grid would be far
    // worse than losing one seed out of the search.
    return WordSearchPuzzle(
      size: size,
      grid: fallback ?? grid,
      placements: placements,
    );
  }

  Placement? _tryPlace(
    Prng prng,
    List<String> grid,
    int size,
    String word,
    List<GridDirection> directions,
  ) {
    for (var attempt = 0; attempt < 220; attempt++) {
      final dir = directions[prng.nextInt(directions.length)];
      final row = prng.nextInt(size);
      final col = prng.nextInt(size);

      final endRow = row + dir.dy * (word.length - 1);
      final endCol = col + dir.dx * (word.length - 1);
      if (endRow < 0 || endRow >= size || endCol < 0 || endCol >= size) {
        continue;
      }

      var fits = true;
      for (var i = 0; i < word.length; i++) {
        final cell = (row + dir.dy * i) * size + (col + dir.dx * i);
        final existing = grid[cell];
        if (existing.isNotEmpty && existing != word[i]) {
          fits = false;
          break;
        }
      }
      if (!fits) continue;

      for (var i = 0; i < word.length; i++) {
        grid[(row + dir.dy * i) * size + (col + dir.dx * i)] = word[i];
      }
      return Placement(word: word, row: row, col: col, direction: dir);
    }
    return null;
  }

  /// §13 exempts Word Search from strict uniqueness — the grid has one intended
  /// placement per word — but the verifier must still confirm no word appears
  /// incidentally in a second location, and no filler run accidentally spells
  /// an entry from the blocklist.
  @override
  Future<ValidationResult> validate(PuzzleData puzzle) async {
    final p = puzzle as WordSearchPuzzle;
    final blocked = (await bank()).blocked;

    if (p.placements.length < 3) {
      return const ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: 'too few words placed',
      );
    }

    final problem = problemWith(p, blocked);
    if (problem != null) {
      return ValidationResult(
        uniqueSolution: false,
        difficultyScore: -1,
        hardestTechnique: problem,
      );
    }

    final directionsUsed =
        {for (final pl in p.placements) pl.direction}.length;
    final letters =
        p.placements.fold<int>(0, (sum, pl) => sum + pl.word.length);

    return ValidationResult(
      uniqueSolution: true,
      // Measured off the finished grid, not read back off the settings:
      // how much grid there is to scan, how much of it is hidden words, and
      // how many directions the player has to consider.
      difficultyScore: p.size * p.size + letters + 12 * directionsUsed,
      hardestTechnique: '$directionsUsed directions',
    );
  }

  /// The two things §13 requires of a Word Search grid, in one pass: every
  /// target word appears exactly once, and nothing in the grid spells a blocked
  /// word in any direction. Returns null when the grid is clean.
  ///
  /// Shared by [generate] and [validate] deliberately — the generator uses it
  /// to reject its own filler before the build tool ever sees the seed, and two
  /// separate implementations of "is this grid acceptable" would drift.
  static String? problemWith(WordSearchPuzzle p, Set<String> blocked) {
    final runs = _allRuns(p);

    for (final placement in p.placements) {
      // Both spellings count: finding "star" backwards is still finding it, so
      // a second copy in either orientation is a genuine ambiguity.
      final occurrences = runs[placement.word] ?? 0;
      if (occurrences != 1) {
        return '"${placement.word}" appears $occurrences times';
      }
    }

    for (final word in runs.keys) {
      if (blocked.contains(word)) return 'grid spells a blocked word';
    }
    return null;
  }

  /// Every 3+ letter straight run in the grid, in all eight directions, with
  /// how many times each occurs. Used for both validation checks.
  static Map<String, int> _allRuns(WordSearchPuzzle p) {
    final counts = <String, int>{};
    for (final dir in GridDirection.values) {
      for (var row = 0; row < p.size; row++) {
        for (var col = 0; col < p.size; col++) {
          final buffer = StringBuffer();
          for (var i = 0; i < p.size; i++) {
            final r = row + dir.dy * i;
            final c = col + dir.dx * i;
            if (r < 0 || r >= p.size || c < 0 || c >= p.size) break;
            buffer.write(p.grid[r * p.size + c]);
            if (i >= 2) {
              final run = buffer.toString();
              counts[run] = (counts[run] ?? 0) + 1;
            }
          }
        }
      }
    }
    return counts;
  }
}
