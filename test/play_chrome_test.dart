import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:puzzle_app/games/jigsaw/jigsaw_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';

/// The chrome PlayScreen puts around a board. A module can decline the running
/// clock, and declining it has to take the pause control with it — pausing a
/// clock nobody is watching is a button that does nothing.
void main() {
  late AppDatabase db;
  late AppServices services;

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices.bootstrap(db, settings);
    addTearDown(db.close);
  });

  Future<void> pumpPlay(
    WidgetTester tester,
    GameModule module,
    GameSession session, {
    Size size = const Size(400, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        home: PlayScreen(module: module, session: session),
      ),
    ));
    await tester.pump();
  }

  GameSession jigsawSession(JigsawModule module) => GameSession(
        sessionId: 'chrome-j',
        gameId: module.id,
        generatorVersion: JigsawModule.version,
        boardState: JigsawState.fresh(
          imagePath: 'unused.jpg',
          thumbnailPath: null,
          imageWidth: 400,
          imageHeight: 300,
          cut: JigsawCut.fromSeed(7, 2, 2),
          boardSize: const Size(400, 300),
        ),
        label: 'Chrome test',
      );

  testWidgets('a jigsaw carries no clock and no pause', (tester) async {
    final module = JigsawModule()..bindShell(services);
    await pumpPlay(tester, module, jigsawSession(module));

    expect(find.byIcon(Icons.pause_rounded), findsNothing);
    expect(find.byIcon(Icons.pause), findsNothing);

    // The three-dot menu is back, but not for pause. It was removed when the
    // only thing in it was a pause button for a clock this game does not run;
    // it carries Settings now, which every game has and which a player wants
    // to reach without abandoning the board.
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Pause'), findsNothing);
    expect(find.text('Resume'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(RegExp(r'^\d+:\d\d$')),
      findsNothing,
      reason: 'no running clock on a jigsaw',
    );
  });

  testWidgets('a ladder game keeps its clock', (tester) async {
    final module = SudokuModule()..bindShell(services);
    final puzzle = await module.generate('easy', 1);
    final session = module.createSession(
      puzzle: puzzle,
      tier: 'easy',
      levelIndex: 0,
      seed: 1,
      sessionId: 'chrome-s',
    );
    await pumpPlay(tester, module, session, size: const Size(1000, 900));

    expect(find.textContaining(RegExp(r'^\d+:\d\d$')), findsWidgets);
  });
}
