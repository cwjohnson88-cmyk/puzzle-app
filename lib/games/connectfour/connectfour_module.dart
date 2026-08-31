import 'package:flutter/material.dart';

import '../../shell/owner_unlock.dart';
import '../../shell/registry/game_module.dart';
import 'connectfour_lobby.dart';

export 'connectfour_game.dart';

/// A named colour the player can paint the board or a set of coins with.
///
/// The bracket and coin colours are the one place in this game where a `Color`
/// is written down rather than pulled from `PuzzleTokens`. That is deliberate
/// and it is the same exception Jigsaw's photographs are: these are player-CHOSEN
/// game content, not the app's theme, so they cannot come from a semantic token
/// (there is no single "coin colour" — there are eight, and the player picks).
/// Everything AROUND the board — surfaces, text, chrome — still reads from
/// tokens, and the empty slots are drawn in the theme surface so the frame reads
/// as a window whichever theme is on.
@immutable
class C4Colour {
  /// Human-readable, and the value stored in settings — so the global settings
  /// dropdown reads "Cherry", not an internal id.
  final String name;
  final Color color;

  const C4Colour(this.name, this.color);
}

/// Connect Four — the eighth game, and the second [FreePlayModule].
///
/// It is not a puzzle with one verified solution, so it has no tiers, no
/// manifest and no place in the scoring or progression services. Unlike Jigsaw
/// it owns its WHOLE flow through [buildEntry]: a lobby that offers pass-and-play
/// or a ladder of computer opponents, each pushing its own full-screen match.
/// The shell's puzzle chrome — the running clock, the "Solved." celebration,
/// stars and par — is a poor fit for a game you win, lose or draw, so Connect
/// Four does not route through `PlayScreen` at all. That is why [buildBoard] and
/// the serialize hooks below are never reached.
class ConnectFourModule extends FreePlayModule {
  static const int version = 1;

  /// The computer ladder. "Levels like the other games": each is a rung of
  /// rising strength, unlocked by clearing the one before it.
  static const int levelCount = 8;

  /// Board (bracket) colours. "Classic" is the blue everyone pictures.
  static const List<C4Colour> boardColours = [
    C4Colour('Classic', Color(0xFF1466C7)),
    C4Colour('Teal', Color(0xFF0E7C86)),
    C4Colour('Grape', Color(0xFF6A3AB0)),
    C4Colour('Slate', Color(0xFF37474F)),
    C4Colour('Cherry', Color(0xFFB3243B)),
    C4Colour('Forest', Color(0xFF2E7D46)),
  ];

  /// Coin colours. Red versus Gold is the classic set and the two defaults.
  static const List<C4Colour> coinColours = [
    C4Colour('Red', Color(0xFFE23B36)),
    C4Colour('Gold', Color(0xFFF2C230)),
    C4Colour('Orange', Color(0xFFEF7B26)),
    C4Colour('Green', Color(0xFF34B36B)),
    C4Colour('Sky', Color(0xFF37A0E4)),
    C4Colour('Violet', Color(0xFF9A6BE0)),
    C4Colour('Pink', Color(0xFFEC5B9C)),
    C4Colour('Silver', Color(0xFFB9C2CC)),
  ];

  static const boardColour = GameSetting(
    key: 'board_colour',
    label: 'Board colour',
    type: SettingType.choice,
    defaultValue: 'Classic',
    choices: ['Classic', 'Teal', 'Grape', 'Slate', 'Cherry', 'Forest'],
  );

  static const coinOne = GameSetting(
    key: 'coin_one',
    label: 'Your coins',
    type: SettingType.choice,
    defaultValue: 'Red',
    choices: ['Red', 'Gold', 'Orange', 'Green', 'Sky', 'Violet', 'Pink', 'Silver'],
  );

  static const coinTwo = GameSetting(
    key: 'coin_two',
    label: 'Opponent coins',
    type: SettingType.choice,
    defaultValue: 'Gold',
    choices: ['Red', 'Gold', 'Orange', 'Green', 'Sky', 'Violet', 'Pink', 'Silver'],
  );

  /// Highest computer level cleared, 0 = none yet. Not shown in the settings
  /// list — it is progress, not an option — but it rides the same store so it
  /// survives a restart. Level `n` is playable while `n <= cleared + 1`.
  static const _clearedLevel = GameSetting(
    key: 'cleared_level',
    label: 'Levels cleared',
    type: SettingType.choice,
    defaultValue: 0,
  );

  static C4Colour boardColourByName(String name) => boardColours
      .firstWhere((c) => c.name == name, orElse: () => boardColours.first);

  static C4Colour coinColourByName(String name) => coinColours
      .firstWhere((c) => c.name == name, orElse: () => coinColours.first);

  /// The difficulty dials for a computer level (1..[levelCount]): how far it
  /// looks and how often it throws a move away. The low rungs blunder a lot and
  /// look shallow, which is what makes them winnable; the top rungs play the
  /// solved game very nearly perfectly.
  static ({int depth, double blunder}) tuningFor(int level) => switch (level) {
        // Even the first rung now looks three moves ahead (and always takes a
        // win and blocks a loss); it just throws a move away a little under half
        // the time, which is what keeps it beatable. The top rungs search deep
        // enough to punish any mistake — Connect Four is a solved game, so a
        // 12-ply search plays very close to perfectly.
        1 => (depth: 3, blunder: 0.40),
        2 => (depth: 4, blunder: 0.28),
        3 => (depth: 5, blunder: 0.18),
        4 => (depth: 6, blunder: 0.10),
        5 => (depth: 7, blunder: 0.05),
        6 => (depth: 8, blunder: 0.0),
        7 => (depth: 9, blunder: 0.0),
        _ => (depth: 10, blunder: 0.0),
      };

  // Six letters or fewer, so the longest never truncates in a 4-across tile.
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

  /// Records that [level] was beaten, unlocking the next. Never regresses.
  Future<void> markLevelCleared(int level) async {
    if (level <= clearedLevels()) return;
    await shell.setSettingValue(id, _clearedLevel, level);
  }

  // ---------------------------------------------------- saved match (resume)

  /// The in-progress match, as a JSON string, so a two-player game survives
  /// leaving the app, switching games or shutting the phone off. Not a visible
  /// option — like [_clearedLevel] it just rides the settings store. Empty
  /// means there is nothing to resume.
  static const _savedMatch = GameSetting(
    key: 'saved_match',
    label: 'Saved match',
    type: SettingType.choice,
    defaultValue: '',
  );

  /// The saved match JSON, or null if there is none to resume.
  String? loadSavedMatch() {
    final raw = shell.settingValue<String>(id, _savedMatch);
    return raw.isEmpty ? null : raw;
  }

  Future<void> saveMatch(String json) =>
      shell.setSettingValue(id, _savedMatch, json);

  Future<void> clearSavedMatch() => shell.setSettingValue(id, _savedMatch, '');

  // ---------------------------------------------------------- module surface

  @override
  String get id => 'connectfour';

  @override
  String get displayName => 'Connect Four';

  @override
  IconData get icon => Icons.grid_view_rounded;

  @override
  int get generatorVersion => version;

  /// No clock, no pause — Connect Four is not timed.
  @override
  bool get showsTimer => false;

  @override
  Widget buildEntry(BuildContext context) => ConnectFourLobby(module: this);

  @override
  Future<FreePlayProgress> summarize() async {
    final cleared = clearedLevels();
    final subtitle = cleared <= 0
        ? 'Two players or the computer'
        : 'Cleared $cleared of $levelCount levels';
    return FreePlayProgress(
      sessionCount: cleared,
      subtitle: subtitle,
      fraction: cleared <= 0 ? 0 : cleared / levelCount,
    );
  }

  @override
  List<GameSetting> get settings => const [boardColour, coinOne, coinTwo];

  @override
  List<GameSetting> get progressSettings => const [_clearedLevel, _savedMatch];

  @override
  String get objective =>
      'Be the first to line up four of your coins in a row.';

  @override
  List<String> get howToPlay => const [
        'Two players share the one phone, or you take on the computer. On your turn, tap a column to drop a coin into it.',
        'Coins fall to the lowest empty slot in the column, just like the real board.',
        'Line up four of your coins in a row — across, up and down, or on a slant — to win.',
        'If every slot fills up and nobody has four in a row, the game is a draw.',
        'Against the computer you climb a ladder of opponents. Beat one to unlock the next.',
      ];

  @override
  List<String> get tips => const [
        'You can change the board colour and each player\'s coin colour from the paint button, or in Settings.',
        'The middle column is the strongest opening — it touches the most winning lines.',
        'Watch for a row where your opponent has three coins and an open end, and block it.',
      ];

  // The shell never drives Connect Four through PlayScreen, so none of the
  // puzzle-session hooks below are reached. They throw rather than pretend, so
  // a future miswiring surfaces loudly instead of silently doing nothing.

  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      throw UnsupportedError('Connect Four manages its own play flow');

  @override
  Map<String, dynamic> serialize(GameSession session) =>
      throw UnsupportedError('Connect Four keeps no shell session');

  @override
  GameSession deserialize(Map<String, dynamic> json) =>
      throw UnsupportedError('Connect Four keeps no shell session');

  @override
  HintResult? applyHint(GameSession session) => null;
}
