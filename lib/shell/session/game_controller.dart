import 'dart:async';

import 'package:flutter/foundation.dart';

import '../registry/game_module.dart';
import 'session_repository.dart';

/// Owns the clock and the autosave for one live session.
///
/// §6: "losing progress is the single worst bug this app can have." So writes
/// are debounced to at most once per 2 seconds, there is a slow heartbeat while
/// the clock runs, and every pause/background/dispose forces an immediate
/// flush.
class GameController extends ChangeNotifier {
  static const _debounce = Duration(seconds: 2);
  static const _heartbeat = Duration(seconds: 10);
  static const _tick = Duration(milliseconds: 250);

  final GameModule module;
  final GameSession session;
  final SessionRepository _repo;

  final Stopwatch _stopwatch = Stopwatch();
  final Duration _baseElapsed;

  Timer? _ticker;
  Timer? _debounceTimer;
  Timer? _heartbeatTimer;
  bool _dirty = false;
  bool _paused = false;
  bool _disposed = false;

  GameController({
    required this.module,
    required this.session,
    required SessionRepository repository,
  })  : _repo = repository,
        _baseElapsed = session.elapsed {
    session.addListener(_onSessionChanged);
    if (!session.isComplete) resume();
  }

  bool get isPaused => _paused;

  /// Test-only pin for the play clock. Production never sets it.
  ///
  /// [elapsed] is driven by a real [Stopwatch], so everything that renders it —
  /// the app-bar clock, the completion sheet's time stat — depends on how long
  /// the test harness itself took to run. That is correct for a stopwatch and
  /// fatal for a screenshot. The completion goldens were captured at 00:02
  /// (light) and 00:01 (dark) purely by timing luck, and the same code re-ran
  /// at 00:04 once the full suite's parallel load slowed the 81 taps down —
  /// a golden that fails on a busy machine and passes on an idle one. Pinning
  /// this makes the captures reproducible without freezing the real clock.
  @visibleForTesting
  static Duration? debugElapsedOverride;

  Duration get elapsed =>
      debugElapsedOverride ?? (_baseElapsed + _stopwatch.elapsed);

  void _onSessionChanged() {
    _dirty = true;
    _scheduleSave();
    notifyListeners();
  }

  void _scheduleSave() {
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(_debounce, flush);
  }

  /// User-initiated pause. Shows the veil (`isPaused`) and stops the clock.
  void pause() {
    if (_paused) return;
    _paused = true;
    _stopClock();
    flush();
    notifyListeners();
  }

  /// User-initiated resume from the veil.
  void resume() {
    if (session.isComplete) return;
    _paused = false;
    _startClock();
    notifyListeners();
  }

  /// The app is going to the background. Stop the clock and write now.
  ///
  /// The lifecycle hooks used to only flush, which wrote the elapsed time but
  /// left the [Stopwatch] running — so a phone call or a locked screen kept the
  /// clock accruing, and the player came back to an inflated time that could
  /// cost a star on a level they had played perfectly. This does NOT touch
  /// [_paused]: backgrounding is not the user asking to pause, so no veil is
  /// shown and a manual pause already in effect is left exactly as it was.
  void onBackground() {
    _stopClock();
    flush();
  }

  /// The app has come back to the foreground. Resume the clock unless the user
  /// had paused it by hand, or the puzzle is already finished.
  void onForeground() {
    if (_paused || session.isComplete) return;
    _startClock();
  }

  void _stopClock() {
    _stopwatch.stop();
    _ticker?.cancel();
    _ticker = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _startClock() {
    if (session.isComplete) return;
    _stopwatch.start();
    _ticker ??= Timer.periodic(_tick, (_) {
      session.elapsed = elapsed;
      notifyListeners();
    });
    _heartbeatTimer ??= Timer.periodic(_heartbeat, (_) => flush());
  }

  void complete() {
    _stopClock();
    session.elapsed = elapsed;
    session.markComplete();
  }

  /// Writes now, bypassing the debounce. Safe to call redundantly.
  Future<void> flush() async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    if (_disposed) return;
    session.elapsed = elapsed;
    if (session.isComplete) return; // the run row supersedes the session row
    _dirty = false;
    await _repo.save(module, session);
  }

  bool get hasUnsavedChanges => _dirty;

  @override
  void dispose() {
    session.removeListener(_onSessionChanged);
    _ticker?.cancel();
    _heartbeatTimer?.cancel();
    _debounceTimer?.cancel();
    _stopwatch.stop();
    // Fire-and-forget: dispose cannot await, but the write must still happen.
    //
    // It is allowed to fail. Dispose runs while everything around it is being
    // torn down, and the database may already be closed — losing the last
    // fraction of a second of elapsed time is not worth an unhandled async
    // error during shutdown. Every meaningful change was already flushed by the
    // debounce or the lifecycle hooks.
    if (!session.isComplete) {
      session.elapsed = elapsed;
      unawaited(_repo.save(module, session).catchError((Object _) {}));
    }
    _disposed = true;
    super.dispose();
  }
}
