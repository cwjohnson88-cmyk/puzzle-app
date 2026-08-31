import 'package:flutter/material.dart';

import '../../shell/owner_unlock.dart';
import '../../shell/registry/game_module.dart';
import 'othello_lobby.dart';

export 'othello_game.dart';

/// A named colour the player can paint the felt or a set of discs with. The one
/// place a `Color` is written down rather than pulled from `PuzzleTokens` — the
/// same player-chosen-content exception Connect Four's coins and Jigsaw's photo
/// are. Everything around the board still reads from tokens.
@immutable
class OColour {
  final String name;
  final Color color;
  const OColour(this.name, this.color);
}

/// Othello (Reversi) — the ninth game, and the third [FreePlayModule].
///
/// Like Connect Four it is a live two-player / vs-computer game with no verified
/// puzzle, so it owns its whole flow (lobby -> full-screen match) rather than the
/// shell's stars/par/"Solved!" chrome, and [buildBoard] and the serialize hooks
/// are never reached. The computer runs in a background isolate so the deep
/// levels never freeze the board.
class OthelloModule extends FreePlayModule {
  static const int version = 1;
  static const int levelCount = 8;

  /// Felt (board) colours. Classic green is the default and the one everyone
  /// pictures.
  static const List<OColour> feltColours = [
    OColour('Green', Color(0xFF157A45)),
    OColour('Teal', Color(0xFF0E7C86)),
    OColour('Ocean', Color(0xFF1F5FA8)),
    OColour('Walnut', Color(0xFF6B4A2E)),
    OColour('Slate', Color(0xFF3B4652)),
    OColour('Wine', Color(0xFF7A2140)),
  ];

  /// Disc colours. Black versus Ivory is the classic set and the two defaults.
  static const List<OColour> discColours = [
    OColour('Black', Color(0xFF17181C)),
    OColour('Ivory', Color(0xFFF3EFE3)),
    OColour('Red', Color(0xFFE23B36)),
    OColour('Gold', Color(0xFFF2C230)),
    OColour('Ocean', Color(0xFF2E86DE)),
    OColour('Green', Color(0xFF34B36B)),
    OColour('Violet', Color(0xFF9A6BE0)),
    OColour('Coral', Color(0xFFEF7B6B)),
  ];

  static const feltColour = GameSetting(
    key: 'felt_colour',
    label: 'Board colour',
    type: SettingType.choice,
    defaultValue: 'Green',
    choices: ['Green', 'Teal', 'Ocean', 'Walnut', 'Slate', 'Wine'],
  );

  static const discOne = GameSetting(
    key: 'disc_one',
    label: 'Your discs',
    type: SettingType.choice,
    defaultValue: 'Black',
    choices: ['Black', 'Ivory', 'Red', 'Gold', 'Ocean', 'Green', 'Violet', 'Coral'],
  );

  static const discTwo = GameSetting(
    key: 'disc_two',
    label: 'Opponent discs',
    type: SettingType.choice,
    defaultValue: 'Ivory',
    choices: ['Black', 'Ivory', 'Red', 'Gold', 'Ocean', 'Green', 'Violet', 'Coral'],
  );

  static const _clearedLevel = GameSetting(
    key: 'cleared_level',
    label: 'Levels cleared',
    type: SettingType.choice,
    defaultValue: 0,
  );

  static OColour feltColourByName(String name) => feltColours
      .firstWhere((c) => c.name == name, orElse: () => feltColours.first);

  static OColour discColourByName(String name) => discColours
      .firstWhere((c) => c.name == name, orElse: () => discColours.first);

  /// Difficulty dials per level (1..[levelCount]): search depth and how often it
  /// throws a move away. The top rungs never blunder and search deep enough to
  /// hold the corners and punish a loose move.
  static ({int depth, double blunder}) tuningFor(int level) => switch (level) {
        1 => (depth: 2, blunder: 0.35),
        2 => (depth: 3, blunder: 0.28),
        3 => (depth: 4, blunder: 0.20),
        4 => (depth: 4, blunder: 0.12),
        5 => (depth: 5, blunder: 0.06),
        6 => (depth: 5, blunder: 0.02),
        7 => (depth: 6, blunder: 0.0),
        _ => (depth: 7, blunder: 0.0),
      };

  static const List<String> levelNames = [
    'Rookie',
    'Casual',
    'Steady',
    'Sharp',
    'Tough',
    'Expert',
    'Master',
    'Legend',
  ];

  static String levelName(int level) =>
      levelNames[(level - 1).clamp(0, levelNames.length - 1)];

  // --------------------------------------------------------------- progress

  int clearedLevels() => shell.settingValue<int>(id, _clearedLevel);
  bool isLevelUnlocked(int level) =>
      OwnerUnlock.enabled || level <= clearedLevels() + 1;
  bool isLevelCleared(int level) => level <= clearedLevels();

  Future<void> markLevelCleared(int level) async {
    if (level <= clearedLevels()) return;
    await shell.setSettingValue(id, _clearedLevel, level);
  }

  // ---------------------------------------------------- saved match (resume)

  /// The in-progress match, as a JSON string, so a two-player game survives
  /// leaving the app, switching games or shutting the phone off. Like
  /// [_clearedLevel] it just rides the settings store; empty means nothing to
  /// resume.
  static const _savedMatch = GameSetting(
    key: 'saved_match',
    label: 'Saved match',
    type: SettingType.choice,
    defaultValue: '',
  );

  String? loadSavedMatch() {
    final raw = shell.settingValue<String>(id, _savedMatch);
    return raw.isEmpty ? null : raw;
  }

  Future<void> saveMatch(String json) =>
      shell.setSettingValue(id, _savedMatch, json);

  Future<void> clearSavedMatch() => shell.setSettingValue(id, _savedMatch, '');

  // ---------------------------------------------------------- module surface

  @override
  String get id => 'othello';

  @override
  String get displayName => 'Othello';

  @override
  IconData get icon => Icons.circle_outlined;

  @override
  int get generatorVersion => version;

  @override
  bool get showsTimer => false;

  @override
  Widget buildEntry(BuildContext context) => OthelloLobby(module: this);

  @override
  Future<FreePlayProgress> summarize() async {
    final cleared = clearedLevels();
    return FreePlayProgress(
      sessionCount: cleared,
      subtitle: cleared <= 0
          ? 'Two players or the computer'
          : 'Cleared $cleared of $levelCount levels',
      fraction: cleared <= 0 ? 0 : cleared / levelCount,
    );
  }

  @override
  List<GameSetting> get settings => const [feltColour, discOne, discTwo];

  @override
  List<GameSetting> get progressSettings => const [_clearedLevel, _savedMatch];

  @override
  String get objective =>
      'Finish with more of your discs on the board than your opponent.';

  @override
  List<String> get howToPlay => const [
        'Two players share the one phone, or you take on the computer. Black always moves first.',
        'You can only play where your disc traps a straight line of the opponent\'s discs between it and another of your own.',
        'Every disc you trap that way — across, up and down, or on a slant — flips to your colour.',
        'If you have no move that traps anything, your turn is skipped and the other player goes again.',
        'When neither player can move, whoever has more discs wins.',
      ];

  @override
  List<String> get tips => const [
        'The four corners can never be flipped, so they are the squares worth fighting for.',
        'Holding more discs early is not really an advantage — keeping good moves open matters more.',
        'You can change the felt and each player\'s disc colour from the paint button, or in Settings.',
      ];

  // The shell never drives Othello through PlayScreen, so these are unreached.

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      throw UnsupportedError('Othello manages its own play flow');

  @override
  Map<String, dynamic> serialize(GameSession session) =>
      throw UnsupportedError('Othello keeps no shell session');

  @override
  GameSession deserialize(Map<String, dynamic> json) =>
      throw UnsupportedError('Othello keeps no shell session');

  @override
  HintResult? applyHint(GameSession session) => null;
}
