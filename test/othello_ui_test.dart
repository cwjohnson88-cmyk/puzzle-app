import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/othello/othello_board.dart';
import 'package:puzzle_app/games/othello/othello_match.dart';
import 'package:puzzle_app/games/othello/othello_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';

/// Drives the real Othello match: taps place discs and flip the trapped line,
/// and the computer takes its turn.
void main() {
  late AppDatabase db;
  late AppServices services;
  late OthelloModule module;

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices.bootstrap(db, settings);
    module = installedModules.whereType<OthelloModule>().first;
    OthelloMatch.debugSyncThink = true;
    addTearDown(() => OthelloMatch.debugSyncThink = false);
    addTearDown(db.close);
  });

  Future<void> pumpMatch(
    WidgetTester tester, {
    required OthelloMode mode,
    int level = 1,
  }) async {
    tester.view.physicalSize = const Size(520, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: OthelloMatch(module: module, mode: mode, aiLevel: level),
      ),
    ));
    await tester.pump();
  }

  OthelloState boardState(WidgetTester tester) =>
      tester.widget<OthelloBoard>(find.byType(OthelloBoard)).state;

  Future<void> tapSquare(WidgetTester tester, int row, int col) async {
    final rect = tester.getRect(find.byType(OthelloBoard));
    final cell = rect.width / kOthelloSize;
    await tester.tapAt(
        Offset(rect.left + (col + 0.5) * cell, rect.top + (row + 0.5) * cell));
    await tester.pump();
  }

  testWidgets('pass-and-play: a legal move flips the trapped line',
      (tester) async {
    await pumpMatch(tester, mode: OthelloMode.pass);
    expect(boardState(tester).count(oDark), 2);

    // Dark plays d3, trapping the light disc at d4.
    await tapSquare(tester, 2, 3);

    final s = boardState(tester);
    expect(s.count(oDark), 4, reason: 'placed disc plus one flip');
    expect(s.count(oLight), 1);
    expect(s.current, oLight, reason: 'turn passes to light');
    expect(find.textContaining('turn'), findsOneWidget);
  });

  testWidgets('an illegal tap does nothing', (tester) async {
    await pumpMatch(tester, mode: OthelloMode.pass);
    await tapSquare(tester, 0, 0); // corner traps nothing
    final s = boardState(tester);
    expect(s.count(oDark), 2, reason: 'no disc placed');
    expect(s.current, oDark, reason: 'still dark to move');
  });

  testWidgets('against the computer, the opponent replies', (tester) async {
    await pumpMatch(tester, mode: OthelloMode.ai, level: 1);
    expect(find.text('Your turn'), findsOneWidget);

    await tapSquare(tester, 2, 3); // human (dark) opens
    await tester.pump(const Duration(milliseconds: 600)); // let the AI move

    // The computer has replied and handed the turn back.
    expect(find.text('Your turn'), findsOneWidget);
    expect(boardState(tester).cells.where((c) => c != oEmpty).length,
        greaterThanOrEqualTo(6),
        reason: 'both sides have placed');
  });
}
