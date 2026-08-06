import '../app.dart';
import '../progression/ladder.dart';
import '../registry/game_module.dart';

class LaunchedLevel {
  final GameSession session;
  final Duration par;

  /// True when a saved session existed and was thrown away because the
  /// generator moved on (§3.3). The caller shows a one-line notice.
  final bool discardedForVersion;

  /// True when play resumed from a saved session rather than starting fresh.
  final bool resumed;

  const LaunchedLevel({
    required this.session,
    required this.par,
    required this.discardedForVersion,
    required this.resumed,
  });
}

/// The one path from "player tapped level 12" to a live [GameSession]:
/// manifest lookup, resume attempt, deterministic generation.
class LevelLauncher {
  final AppServices services;

  LevelLauncher(this.services);

  static int _counter = 0;

  static String newSessionId(String gameId) {
    _counter++;
    return '$gameId-${DateTime.now().microsecondsSinceEpoch}-$_counter';
  }

  Future<LaunchedLevel> launch(
    LadderModule module,
    TierId tier,
    int levelIndex,
  ) async {
    final manifest = await services.manifests.load(module);
    final par = manifest.parFor(tier);

    final restored = await services.sessions.restoreLevel(
      module,
      tier,
      levelIndex,
    );
    if (restored.session != null) {
      return LaunchedLevel(
        session: restored.session!,
        par: par,
        discardedForVersion: false,
        resumed: true,
      );
    }

    // A stale exclusive session for a different level of the same game would
    // violate the unique index on the next save, so clear it first.
    if (!module.supportsConcurrentSessions) {
      for (final row in await services.sessions.listFor(module.id)) {
        await services.sessions.delete(row.id);
      }
    }

    final seed = manifest.seedFor(tier, levelIndex);
    final puzzle = await module.generate(tier, seed);
    final session = module.createSession(
      puzzle: puzzle,
      tier: tier,
      levelIndex: levelIndex,
      seed: seed,
      sessionId: newSessionId(module.id),
    );

    await services.db.touchGame(module.id);
    await services.sessions.save(module, session);

    return LaunchedLevel(
      session: session,
      par: par,
      discardedForVersion: restored.discardedForVersion,
      resumed: false,
    );
  }
}
