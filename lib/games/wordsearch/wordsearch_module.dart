import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'wordsearch_board.dart';
import 'wordsearch_generator.dart';

export 'wordsearch_generator.dart'
    show WordSearchPuzzle, WordSearchState, Placement, GridDirection;

/// Phase 3 (§12). The cheapest generator, and the first game to need a bundled
/// content asset.
///
/// §7 lists "allow diagonals" and "allow reversed" as per-game settings. They
/// are not settings here, and cannot be: both are generation parameters, and
/// level seeds are fixed in a build-time-verified manifest (§3.4), so flipping
/// one at runtime would silently produce a different puzzle than the one that
/// was validated. They are tier properties instead — Easy is orthogonal-only,
/// Hard and Expert allow both.
class WordSearchModule extends LadderModule {
  /// How the word lists are read. Overridable for the same reason
  /// `SeedManifestLoader` takes a reader: an asset load through the test
  /// binding never completes after the first `testWidgets` case, so anything
  /// that reaches for `rootBundle` simply hangs — which is why the Word Search
  /// board could not be captured or driven in a widget test at all. Leave it
  /// null in the app.
  static Future<String> Function(String path)? debugAssetReader;

  static Future<String> _read(String path) =>
      (debugAssetReader ?? rootBundle.loadString)(path);

  late final WordSearchGenerator _generator = WordSearchGenerator(
    loadBank: () async => WordBank.parse(
      await _read('assets/wordlist/words.txt'),
      await _read('assets/wordlist/blocklist.txt'),
    ),
  );

  static const highlightFound = GameSetting(
    key: 'highlight_found',
    label: 'Keep found words highlighted',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const showWordLengths = GameSetting(
    key: 'show_word_lengths',
    label: 'Show word lengths',
    type: SettingType.toggle,
    defaultValue: false,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Word Search';

  @override
  IconData get icon => Icons.search;

  @override
  int get generatorVersion => _generator.generatorVersion;

  @override
  List<Tier> get tiers => _generator.tiers;

  @override
  Future<PuzzleData> generate(TierId tier, int seed) =>
      _generator.generate(tier, seed);

  @override
  Future<ValidationResult> validate(PuzzleData puzzle) =>
      _generator.validate(puzzle);

  @override
  Duration par(TierId tier) => _generator.par(tier);

  @override
  int starsFor(RunRecord run) => defaultStarsFor(run, par(run.tier));

  @override
  GameSession createSession({
    required PuzzleData puzzle,
    required TierId tier,
    required int levelIndex,
    required int seed,
    required String sessionId,
  }) =>
      GameSession(
        sessionId: sessionId,
        gameId: id,
        generatorVersion: generatorVersion,
        tier: tier,
        levelIndex: levelIndex,
        seed: seed,
        boardState: WordSearchState.fresh(puzzle as WordSearchPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      WordSearchBoard(module: this, session: session);

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as WordSearchState;
    return {
      'size': s.size,
      'grid': s.grid.join(),
      'placements': [
        for (final p in s.placements)
          '${p.word},${p.row},${p.col},${p.direction.index}',
      ],
      'found': s.found.toList()..sort(),
      'hinted': s.hinted.toList()..sort(),
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    final placements = [
      for (final raw in (board['placements'] as List).cast<String>())
        _parsePlacement(raw),
    ];
    return GameSession.fromIdentityJson(
      json,
      WordSearchState(
        size: board['size'] as int,
        grid: (board['grid'] as String).split(''),
        placements: placements,
        found: (board['found'] as List).cast<int>().toSet(),
        hinted: (board['hinted'] as List?)?.cast<int>().toSet() ?? <int>{},
      ),
    );
  }

  static Placement _parsePlacement(String raw) {
    final parts = raw.split(',');
    return Placement(
      word: parts[0],
      row: int.parse(parts[1]),
      col: int.parse(parts[2]),
      direction: GridDirection.values[int.parse(parts[3])],
    );
  }

  /// §9: highlights one word's first letter.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as WordSearchState;
    for (var i = 0; i < s.placements.length; i++) {
      if (s.found.contains(i)) continue;
      final p = s.placements[i];
      final cell = p.row * s.size + p.col;
      if (s.hinted.contains(cell)) continue;
      s.hinted.add(cell);
      return HintResult(
        '"${p.word}" starts at R${p.row + 1}C${p.col + 1}',
        focus: cell,
      );
    }
    return null;
  }

  @override
  bool isSolved(GameSession session) =>
      (session.boardState as WordSearchState).isSolved;

  @override
  String get objective =>
      'Find every word from the list, hidden in the grid of letters.';

  @override
  List<String> get howToPlay => const [
        'The words under the grid are hidden inside it. Each runs in a straight line — across, down or diagonally — and on harder levels may run backwards.',
        'Drag from the first letter of a word to its last letter. Let go, and if it matches a word on the list it is yours.',
        'A found word is ringed on the grid and crossed off the list.',
        'Find every word to finish. Tracing something that is not a word costs nothing.',
      ];

  @override
  List<String> get tips => const [
        'Start with the unusual letters. A J, Q, X or Z belongs to a word almost nothing else could be.',
      ];

  @override
  List<GameSetting> get settings =>
      const [tileSizeSetting, highlightFound, showWordLengths];
}
