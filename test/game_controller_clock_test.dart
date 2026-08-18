import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/session/game_controller.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';

/// The play clock must not keep running while the app is in the background.
///
/// The lifecycle hooks used to only flush, leaving the Stopwatch running — so a
/// phone call or a locked screen inflated the elapsed time, and a two-minute
/// interruption could cost the third star on a level played perfectly.
void main() {
  Future<void> tick() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  test('the clock stops while backgrounded and resumes on return', () async {
    final db = AppDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SessionRepository(db);
    final module = installedModules.whereType<SudokuModule>().first;
    final session = module.createSession(
      puzzle: await module.generate('easy', 4242),
      tier: 'easy',
      levelIndex: 0,
      seed: 4242,
      sessionId: 'clock',
    );

    final controller =
        GameController(module: module, session: session, repository: repo);
    addTearDown(controller.dispose);

    // Playing: the clock advances.
    await tick();
    final running = controller.elapsed;
    await tick();
    expect(controller.elapsed, greaterThan(running));

    // Backgrounded: the clock is frozen, however long we wait.
    controller.onBackground();
    final atBackground = controller.elapsed;
    await tick();
    await tick();
    expect(controller.elapsed, atBackground,
        reason: 'the stopwatch must not accrue in the background');

    // Foregrounded: it runs again.
    controller.onForeground();
    await tick();
    expect(controller.elapsed, greaterThan(atBackground),
        reason: 'and picks up where it left off on return');
  });

  test('returning to the foreground does not undo a manual pause', () async {
    final db = AppDatabase.withExecutor(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = SessionRepository(db);
    final module = installedModules.whereType<SudokuModule>().first;
    final session = module.createSession(
      puzzle: await module.generate('easy', 99),
      tier: 'easy',
      levelIndex: 0,
      seed: 99,
      sessionId: 'clock2',
    );
    final controller =
        GameController(module: module, session: session, repository: repo);
    addTearDown(controller.dispose);

    controller.pause();
    expect(controller.isPaused, isTrue);
    final atPause = controller.elapsed;

    // A background/foreground cycle while hand-paused must leave the clock
    // stopped and the veil up.
    controller.onBackground();
    controller.onForeground();
    await tick();
    expect(controller.isPaused, isTrue);
    expect(controller.elapsed, atPause,
        reason: 'foregrounding must not silently resume a hand-paused clock');
  });
}
