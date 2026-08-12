import '../persistence/settings_store.dart';
import '../registry/game_module.dart';

/// §9. Hints are built but gated: off by default, a fixed budget when on, no
/// replenishment of any kind. A hint is a small self-imposed cost, nothing more.
class HintService {
  static const int budgetPerPuzzle = 3;

  final SettingsStore _settings;

  HintService(this._settings);

  bool get enabled => _settings.hintsEnabled;

  int remaining(GameSession session) =>
      (budgetPerPuzzle - session.hintsUsed).clamp(0, budgetPerPuzzle);

  bool canUse(GameSession session) =>
      enabled && !session.isComplete && remaining(session) > 0;

  /// Applies one hint. A module that returns null found nothing useful to
  /// reveal, and that does NOT spend the player's budget.
  HintResult? use(GameModule module, GameSession session) {
    if (!canUse(session)) return null;
    final result = module.applyHint(session);
    if (result == null) return null;
    session.hintsUsed++;
    // A hint can finish the puzzle — most obviously the one a player spends on
    // the last square. Nothing else was going to notice: the boards call
    // markComplete from their own input paths, and a hint does not go through
    // one.
    if (module.isSolved(session)) session.markComplete();
    session.markChanged();
    return result;
  }
}
