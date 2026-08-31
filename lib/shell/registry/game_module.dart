import 'package:flutter/widgets.dart';

import '../progression/ladder.dart';
import '../progression/seed_manifest.dart' show ManifestSubject;
import '../scoring/run_record.dart';
import 'puzzle_data.dart';

export 'puzzle_data.dart' show PuzzleData, ValidationResult;

class HintResult {
  /// Shown to the player, e.g. 'Revealed a cell in row 4'.
  final String description;

  /// Optional coordinate the board may animate to. Module-defined.
  final Object? focus;

  const HintResult(this.description, {this.focus});
}

enum SettingType { toggle, choice, slider }

class GameSetting {
  final String key;
  final String label;
  final SettingType type;
  final Object defaultValue;
  final List<Object>? choices;

  /// Slider bounds. Ignored for other types.
  final double min;
  final double max;
  final int? divisions;

  const GameSetting({
    required this.key,
    required this.label,
    required this.type,
    required this.defaultValue,
    this.choices,
    this.min = 0,
    this.max = 1,
    this.divisions,
  });

  /// Namespaced storage key, so two modules may both declare 'show_hints'.
  String storageKey(String gameId) => '$gameId.$key';
}

/// A shared per-game control for scaling up a board's glyphs and cells, so they
/// are easier to read and tap. A game that wants it just adds [tileSizeSetting]
/// to its [GameModule.settings] and multiplies its cell/glyph sizing by
/// [tileScaleFor] of the stored value. Settings are namespaced by game id, so
/// each game keeps its own choice. The boards already sit in scroll views, so a
/// larger board simply scrolls.
const GameSetting tileSizeSetting = GameSetting(
  key: 'tile_size',
  label: 'Tile size',
  type: SettingType.choice,
  defaultValue: 'Normal',
  choices: ['Normal', 'Large', 'Larger'],
);

/// The scale factor for a [tileSizeSetting] choice. 1.0 leaves a board exactly
/// as it was, so the default changes nothing.
double tileScaleFor(Object? choice) => switch (choice) {
      'Larger' => 1.4,
      'Large' => 1.2,
      _ => 1.0,
    };

/// What a free-play module shows on its home tile in place of ladder progress.
class FreePlayProgress {
  final int sessionCount;

  /// e.g. '3 puzzles in progress'.
  final String subtitle;

  /// 0..1 for the tile's progress bar, or null to hide it.
  final double? fraction;

  const FreePlayProgress({
    required this.sessionCount,
    required this.subtitle,
    this.fraction,
  });

  static const empty =
      FreePlayProgress(sessionCount: 0, subtitle: 'No puzzles yet');
}

/// A live puzzle. The shell owns identity, timer, mistakes and hints; the
/// module owns [boardState] and mutates it in response to input.
///
/// Modules must call [markChanged] after mutating [boardState] — that is what
/// repaints the board and schedules the autosave.
class GameSession extends ChangeNotifier {
  final String sessionId;
  final String gameId;
  final int generatorVersion;

  /// Null for free-play sessions.
  final TierId? tier;
  final int? levelIndex;
  final int? seed;

  Duration elapsed;
  int mistakes;
  int hintsUsed;
  bool isComplete;

  Object boardState;

  /// Free-play only: gallery label and thumbnail.
  String? label;
  String? thumbnailPath;

  GameSession({
    required this.sessionId,
    required this.gameId,
    required this.generatorVersion,
    required this.boardState,
    this.tier,
    this.levelIndex,
    this.seed,
    this.elapsed = Duration.zero,
    this.mistakes = 0,
    this.hintsUsed = 0,
    this.isComplete = false,
    this.label,
    this.thumbnailPath,
  });

  bool get isLadder => tier != null && levelIndex != null;

  void recordMistake() {
    mistakes++;
    notifyListeners();
  }

  void markComplete() {
    if (isComplete) return;
    isComplete = true;
    notifyListeners();
  }

  /// Call after any change to [boardState].
  void markChanged() => notifyListeners();

  /// Identity fields the shell persists alongside the module's board state.
  /// A module's [GameModule.deserialize] receives this map with the board
  /// under the 'board' key.
  Map<String, dynamic> identityJson(Map<String, dynamic> board) => {
        'sessionId': sessionId,
        'gameId': gameId,
        'generatorVersion': generatorVersion,
        'tier': tier,
        'levelIndex': levelIndex,
        'seed': seed,
        'elapsedMs': elapsed.inMilliseconds,
        'mistakes': mistakes,
        'hintsUsed': hintsUsed,
        'isComplete': isComplete,
        'label': label,
        'thumbnailPath': thumbnailPath,
        'board': board,
      };

  /// Rebuilds the shell-owned half of a session. Modules call this from
  /// [GameModule.deserialize] with their own restored board state.
  static GameSession fromIdentityJson(
    Map<String, dynamic> json,
    Object boardState,
  ) =>
      GameSession(
        sessionId: json['sessionId'] as String,
        gameId: json['gameId'] as String,
        generatorVersion: json['generatorVersion'] as int,
        tier: json['tier'] as String?,
        levelIndex: json['levelIndex'] as int?,
        seed: json['seed'] as int?,
        elapsed: Duration(milliseconds: json['elapsedMs'] as int? ?? 0),
        mistakes: json['mistakes'] as int? ?? 0,
        hintsUsed: json['hintsUsed'] as int? ?? 0,
        isComplete: json['isComplete'] as bool? ?? false,
        label: json['label'] as String?,
        thumbnailPath: json['thumbnailPath'] as String?,
        boardState: boardState,
      );
}

/// A saved session as a module sees it. Deliberately not the database row —
/// modules must not depend on the schema.
class SavedSession {
  final String id;
  final String gameId;
  final String? label;
  final String? thumbnailPath;
  final Duration elapsed;
  final DateTime updatedAt;

  const SavedSession({
    required this.id,
    required this.gameId,
    required this.label,
    required this.thumbnailPath,
    required this.elapsed,
    required this.updatedAt,
  });
}

/// The narrow slice of the shell a module is allowed to reach.
///
/// Free-play modules need it because their gallery lists saved sessions and
/// [FreePlayModule.summarize] has no BuildContext to look one up from. Keeping
/// it to an interface stops a game reaching into the database directly.
abstract class ShellAccess {
  Future<List<SavedSession>> savedSessions(String gameId);
  Future<void> persist(GameModule module, GameSession session);
  Future<GameSession?> restoreSession(GameModule module, String sessionId);
  Future<void> discardSession(String sessionId);
  T settingValue<T>(String gameId, GameSetting setting);

  /// Writes one of the module's own settings.
  ///
  /// Lets a board offer a control where the player is actually looking —
  /// Jigsaw's tray size lives on the tray — instead of only in the settings
  /// screen, where nobody thinks to hunt for it.
  Future<void> setSettingValue(
    String gameId,
    GameSetting setting,
    Object? value,
  );
}

/// Everything all seven games share. Home tile, theming, persistence,
/// settings, autosave and [GameScaffold] hang off this.
abstract class GameModule {
  ShellAccess? _shell;

  /// Bound once at bootstrap. Available from the moment the home screen builds.
  ShellAccess get shell => _shell ??
      (throw StateError('$id: shell not bound; call bindShell at bootstrap'));

  void bindShell(ShellAccess access) => _shell = access;

  /// Stable identifier, used as a database key. Never change after ship.
  String get id;

  String get displayName;
  IconData get icon;

  /// Bump on ANY change to generation or puzzle encoding (§3.3).
  int get generatorVersion;

  /// Builds the play surface. The shell supplies chrome (timer, pause, back,
  /// hint button); the module renders only the board.
  Widget buildBoard(BuildContext context, GameSession session);

  /// Board state only. The shell merges in the identity fields.
  Map<String, dynamic> serialize(GameSession session);

  /// [json] is the identity map with the board under 'board'. Implementations
  /// should return `GameSession.fromIdentityJson(json, restoredBoard)`.
  GameSession deserialize(Map<String, dynamic> json);

  /// Applies one hint, mutating board state. Returns null when nothing useful
  /// can be revealed — that costs the player nothing (§9).
  HintResult? applyHint(GameSession session);

  /// Is this session's puzzle finished?
  ///
  /// The shell needs to be able to ask, because not every completion comes
  /// through the board's own input path. A hint mutates the board directly, so
  /// a hint that fills the last square used to leave the level unfinished — no
  /// celebration, no stars, no progression — while the player looked at a
  /// solved puzzle. Every installed game must answer this from its own state;
  /// `test/hints_test.dart` checks that it does.
  bool isSolved(GameSession session) => session.isComplete;

  /// Releases any off-database resources a session owns — files on disk, most
  /// obviously — when that session is thrown away.
  ///
  /// Called from every path that discards a session: the gallery delete, a
  /// progress reset, and free-play completion (a free-play game keeps no run
  /// record, so finishing it deletes the session row outright). Default no-op;
  /// only Jigsaw, which imports a photo per puzzle, has anything to release.
  Future<void> disposeSessionResources(GameSession session) async {}

  /// One line saying what winning looks like. Shown at the top of How to play.
  String get objective => '';

  /// The rules, in plain language, for somebody who has never seen this game.
  ///
  /// Each entry is one short paragraph or step. Written for a first-time
  /// player: no jargon, and specific to how THIS app behaves — whether a wrong
  /// answer is marked, what a long press does, what ends the game. A manual
  /// that describes the generic game and not this one is worse than none.
  List<String> get howToPlay => const [];

  /// Optional extras: controls, scoring, anything that is not a rule.
  /// Rendered under a "Tips" heading.
  List<String> get tips => const [];

  /// Whether the running clock belongs in this game's chrome.
  ///
  /// Elapsed time is ALWAYS tracked — the completion sheet reports it, the
  /// gallery shows it, and the star thresholds in §5 depend on it. This only
  /// controls whether it ticks away in front of the player while they work.
  /// A jigsaw is something you sink into, not a race.
  bool get showsTimer => true;

  /// Fills the per-game action bar slot in GameScaffold (§11.5) — pencil-mark
  /// toggles, flag mode, and so on. The shell owns everything else in the
  /// chrome, so a module never builds its own AppBar.
  List<Widget> buildActions(BuildContext context, GameSession session) =>
      const [];

  List<GameSetting> get settings => const [];

  /// Progress that is stored as a setting but is not an option (computer
  /// ladder rungs, an in-progress match). Reset progress must clear these too.
  List<GameSetting> get progressSettings => const [];

  /// May the player have several sessions of this game open at once?
  /// True for jigsaw only. Drives the sessions table constraint (§6).
  bool get supportsConcurrentSessions => false;
}

abstract class LadderModule extends GameModule implements ManifestSubject {
  /// Ordered easiest to hardest.
  @override
  List<Tier> get tiers;

  /// Same (tier, seed, generatorVersion) must always produce the identical
  /// puzzle, on every platform, forever.
  Future<PuzzleData> generate(TierId tier, int seed);

  /// Wraps generated data into a live session. The shell owns the session's
  /// identity fields; the module owns boardState.
  GameSession createSession({
    required PuzzleData puzzle,
    required TierId tier,
    required int levelIndex,
    required int seed,
    required String sessionId,
  });

  /// Target time for a 3-star run.
  Duration par(TierId tier);

  /// Star thresholds. Most modules should just call [defaultStarsFor].
  int starsFor(RunRecord run);

  /// Used ONLY by tool/build_manifests.dart, never at runtime. Confirms the
  /// puzzle has exactly one solution and reports the hardest technique
  /// required, so seeds can be binned into tiers offline.
  Future<ValidationResult> validate(PuzzleData puzzle);

  Tier tierById(TierId id) => tiers.firstWhere((t) => t.id == id);
}

abstract class FreePlayModule extends GameModule {
  /// Replaces level select. The module owns its gallery and setup screens;
  /// the shell just routes the home tile here.
  Widget buildEntry(BuildContext context);

  /// Progress shown on the home tile, since there is no ladder.
  Future<FreePlayProgress> summarize();
}
