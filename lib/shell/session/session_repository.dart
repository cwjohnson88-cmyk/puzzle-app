import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../persistence/db.dart';
import '../progression/ladder.dart';
import '../registry/game_module.dart';

class RestoreResult {
  final GameSession? session;

  /// True when a saved session was thrown away because the module's generator
  /// has moved on (§3.3). The UI shows a one-line notice.
  final bool discardedForVersion;

  const RestoreResult(this.session, {this.discardedForVersion = false});
}

/// Turns [GameSession] into rows and back. The only place that knows how the
/// shell's identity fields and the module's board state are stitched together.
class SessionRepository {
  final AppDatabase _db;

  SessionRepository(this._db);

  /// §6: exclusive modules get one row per game, enforced by the unique index
  /// on `concurrency_key`; jigsaw keys on the session id and may hold many.
  static String concurrencyKeyFor(GameModule module, String sessionId) =>
      module.supportsConcurrentSessions ? sessionId : module.id;

  Future<void> save(GameModule module, GameSession session) async {
    final board = module.serialize(session);
    await _db.saveSession(SessionsCompanion.insert(
      id: session.sessionId,
      gameId: session.gameId,
      tier: Value(session.tier),
      levelIndex: Value(session.levelIndex),
      seed: Value(session.seed),
      generatorVersion: session.generatorVersion,
      elapsedMs: session.elapsed.inMilliseconds,
      mistakes: session.mistakes,
      hintsUsed: session.hintsUsed,
      boardStateJson: jsonEncode(board),
      label: Value(session.label),
      thumbnailPath: Value(session.thumbnailPath),
      updatedAt: DateTime.now(),
      concurrencyKey: concurrencyKeyFor(module, session.sessionId),
    ));
  }

  Future<void> delete(String sessionId) => _db.deleteSession(sessionId);

  Future<List<SessionRow>> listFor(String gameId) =>
      _db.sessionsForGame(gameId);

  /// Restores a specific saved session by id.
  Future<RestoreResult> restoreById(GameModule module, String sessionId) async {
    final row = await _db.sessionById(sessionId);
    return _restore(module, row);
  }

  /// Restores the saved session for a ladder level, if one matches.
  ///
  /// A row for a different level of the same game is a stale exclusive session
  /// and is dropped, which is what makes "resume where you left off" and
  /// "start this other level" both work with one row per game.
  Future<RestoreResult> restoreLevel(
    LadderModule module,
    TierId tier,
    int levelIndex,
  ) async {
    final rows = await _db.sessionsForGame(module.id);
    for (final row in rows) {
      if (row.tier == tier && row.levelIndex == levelIndex) {
        return _restore(module, row);
      }
    }
    return const RestoreResult(null);
  }

  Future<RestoreResult> _restore(GameModule module, SessionRow? row) async {
    if (row == null) return const RestoreResult(null);

    if (row.generatorVersion != module.generatorVersion) {
      await _db.deleteSession(row.id);
      return const RestoreResult(null, discardedForVersion: true);
    }

    try {
      final board = jsonDecode(row.boardStateJson) as Map<String, dynamic>;
      final session = module.deserialize({
        'sessionId': row.id,
        'gameId': row.gameId,
        'generatorVersion': row.generatorVersion,
        'tier': row.tier,
        'levelIndex': row.levelIndex,
        'seed': row.seed,
        'elapsedMs': row.elapsedMs,
        'mistakes': row.mistakes,
        'hintsUsed': row.hintsUsed,
        'isComplete': false,
        'label': row.label,
        'thumbnailPath': row.thumbnailPath,
        'board': board,
      });
      return RestoreResult(session);
    } catch (_) {
      // A board state the module can no longer read is not recoverable, and
      // keeping it would block every future attempt at this level.
      await _db.deleteSession(row.id);
      return const RestoreResult(null, discardedForVersion: true);
    }
  }
}
