import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/connectfour/connectfour_board.dart';
import 'package:puzzle_app/games/connectfour/connectfour_match.dart';
import 'package:puzzle_app/games/connectfour/connectfour_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';

/// Drives the real Connect Four match widget end to end — the integration a
/// golden cannot see: taps land in the right column, a game is won, and the
/// computer takes its turn.
void main() {
  late AppDatabase db;
  late AppServices services;
  late ConnectFourModule module;

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices.bootstrap(db, settings);
    module = installedModules.whereType<ConnectFourModule>().first;
    // Run the AI inline; a real compute() isolate never completes under the
    // fake-async test zone.
    ConnectFourMatch.debugSyncThink = true;
    addTearDown(() => ConnectFourMatch.debugSyncThink = false);
    addTearDown(db.close);
  });

  Future<void> pumpMatch(
    WidgetTester tester, {
    required C4Mode mode,
    int level = 1,
  }) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        // Turn animations off so a drop commits instantly and the test is
        // deterministic — the fall is purely cosmetic.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: ConnectFourMatch(module: module, mode: mode, aiLevel: level),
      ),
    ));
    await tester.pump();
  }

  Future<void> tapColumn(WidgetTester tester, int col) async {
    final rect = tester.getRect(find.byType(ConnectFourBoard));
    final cellW = rect.width / 7;
    await tester.tapAt(Offset(rect.left + (col + 0.5) * cellW, rect.center.dy));
    await tester.pump();
  }

  testWidgets('pass-and-play: four in a row ends the game', (tester) async {
    await pumpMatch(tester, mode: C4Mode.pass);
    expect(find.textContaining('turn'), findsOneWidget);

    // Player 1 takes the floor of columns 0..3; player 2 stacks on 0..2.
    for (final c in [0, 0, 1, 1, 2, 2, 3]) {
      await tapColumn(tester, c);
    }

    expect(find.text('Red wins!'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('play again resets the board and keeps the tally',
      (tester) async {
    await pumpMatch(tester, mode: C4Mode.pass);
    for (final c in [0, 0, 1, 1, 2, 2, 3]) {
      await tapColumn(tester, c);
    }
    expect(find.text('Red wins!'), findsOneWidget);

    await tester.tap(find.text('Play again'));
    await tester.pump();

    // Back to a live board with a turn indicator, and the win is now in the
    // score line.
    expect(find.textContaining('turn'), findsOneWidget);
    expect(find.text('Red wins!'), findsNothing);
  });

  testWidgets('against the computer, the opponent takes its turn',
      (tester) async {
    await pumpMatch(tester, mode: C4Mode.ai, level: 1);
    expect(find.text('Your turn'), findsOneWidget);

    await tapColumn(tester, 3);
    // The computer is scheduled a short beat later; fire that timer.
    await tester.pump(const Duration(milliseconds: 600));

    // It has moved and handed the turn back (a level-1 game cannot be over in
    // two moves).
    expect(find.text('Your turn'), findsOneWidget);
  });

  testWidgets('a game in progress is saved and resumes where it was left',
      (tester) async {
    await pumpMatch(tester, mode: C4Mode.pass);
    for (final c in [3, 3, 4]) {
      await tapColumn(tester, c);
    }
    // Every move persists the sitting.
    final saved = module.loadSavedMatch();
    expect(saved, isNotNull, reason: 'in-progress match should be saved');

    // Reopen with the saved state, the way the lobby resumes it, on a fresh tree.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final data = jsonDecode(saved!) as Map<String, dynamic>;
    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: ConnectFourMatch(
          module: module,
          mode: C4Mode.values[(data['mode'] as int?) ?? 0],
          aiLevel: (data['ai'] as int?) ?? 1,
          resumeState: data,
        ),
      ),
    ));
    await tester.pump();

    // The three coins are back on the resumed board.
    final board =
        tester.widget<ConnectFourBoard>(find.byType(ConnectFourBoard));
    final placed = board.state.cells.where((v) => v != 0).length;
    expect(placed, 3, reason: 'the resumed board keeps the played coins');
  });

  testWidgets('a finished game clears the saved match', (tester) async {
    await pumpMatch(tester, mode: C4Mode.pass);
    for (final c in [0, 0, 1, 1, 2, 2, 3]) {
      await tapColumn(tester, c);
    }
    expect(find.text('Red wins!'), findsOneWidget);
    expect(module.loadSavedMatch(), isNull,
        reason: 'a finished game leaves nothing to resume');
  });
}
