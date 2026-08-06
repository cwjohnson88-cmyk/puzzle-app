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
  late final WordSearchGenerator _generator = WordSearchGenerator(
    loadBank: () async => WordBank.parse(
      await rootBundle.loadString('assets/wordlist/words.txt'),
      await rootBundle.loadString('assets/wordlist/blocklist.txt'),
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
  List<GameSetting> get settings => const [highlightFound, showWordLengths];
}
