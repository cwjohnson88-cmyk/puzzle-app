import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../shell/progression/ladder.dart';
import '../../shell/registry/game_module.dart';
import '../../shell/scoring/run_record.dart';
import '../../shell/scoring/score_service.dart';
import 'cryptogram_board.dart';
import 'cryptogram_generator.dart';

export 'cryptogram_generator.dart'
    show CryptogramPuzzle, CryptogramState, CryptogramText, alphabet;

/// Phase 6 (§12). The corpus is content rather than code, and it is built and
/// verified by tool/build_cryptogram_corpus.dart before it ever ships.
///
/// §14 asks whether Cryptogram and Codeword should be one module with two modes
/// or two home tiles. Left as one module here — a Codeword is the same cipher
/// with numbers instead of letters and no given words, so it belongs behind a
/// mode switch rather than a second tile. Not built yet.
class CryptogramModule extends LadderModule {
  late final CryptogramGenerator _generator = CryptogramGenerator(
    loadCorpus: () =>
        rootBundle.loadString('assets/cryptogram_texts/texts.json'),
  );

  static const showFrequencies = GameSetting(
    key: 'show_frequencies',
    label: 'Show letter counts',
    type: SettingType.toggle,
    defaultValue: true,
  );

  static const flagConflicts = GameSetting(
    key: 'flag_conflicts',
    label: 'Warn when a letter is used twice',
    type: SettingType.toggle,
    defaultValue: true,
  );

  @override
  String get id => _generator.gameId;

  @override
  String get displayName => 'Cryptogram';

  @override
  IconData get icon => Icons.password_outlined;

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
        boardState: CryptogramState.fresh(puzzle as CryptogramPuzzle),
      );

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      CryptogramBoard(module: this, session: session);

  @override
  Map<String, dynamic> serialize(GameSession session) {
    final s = session.boardState as CryptogramState;
    return {
      'cipherText': s.cipherText,
      'plainText': s.plainText,
      'guesses': s.guesses,
      'revealed': s.revealed.toList()..sort(),
      'selected': s.selected,
    };
  }

  @override
  GameSession deserialize(Map<String, dynamic> json) {
    final board = json['board'] as Map<String, dynamic>;
    return GameSession.fromIdentityJson(
      json,
      CryptogramState(
        cipherText: board['cipherText'] as String,
        plainText: board['plainText'] as String,
        guesses: (board['guesses'] as Map).cast<String, String>(),
        revealed: (board['revealed'] as List).cast<String>().toSet(),
        selected: board['selected'] as String?,
      ),
    );
  }

  /// §9: reveals one letter mapping.
  @override
  HintResult? applyHint(GameSession session) {
    final s = session.boardState as CryptogramState;
    if (s.isSolved) return null;

    // A wrong mapping blocks progress everywhere that letter appears, so clear
    // one before handing out anything new.
    for (final entry in s.guesses.entries) {
      if (s.revealed.contains(entry.key)) continue;
      final index = s.cipherText.indexOf(entry.key);
      if (index >= 0 && s.plainText[index] != entry.value) {
        s.guesses.remove(entry.key);
        return HintResult(
          '"${entry.value.toUpperCase()}" was not right there',
          focus: entry.key,
        );
      }
    }

    for (final cipherLetter in s.cipherLetters) {
      if (s.guesses.containsKey(cipherLetter)) continue;
      final index = s.cipherText.indexOf(cipherLetter);
      final plain = s.plainText[index];
      s.guesses[cipherLetter] = plain;
      s.revealed.add(cipherLetter);
      s.selected = cipherLetter;
      return HintResult(
        '${cipherLetter.toUpperCase()} is ${plain.toUpperCase()}',
        focus: cipherLetter,
      );
    }
    return null;
  }

  @override
  List<GameSetting> get settings => const [showFrequencies, flagConflicts];
}
