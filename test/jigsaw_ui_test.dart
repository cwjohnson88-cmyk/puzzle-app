import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:puzzle_app/games/jigsaw/jigsaw_board.dart';
import 'package:puzzle_app/games/jigsaw/jigsaw_module.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:drift/native.dart';

/// Drives the Jigsaw play surface itself: picking a piece out of the tray,
/// dragging it, and dropping it. None of this was covered before — the geometry
/// and state were unit-tested but the surface a player actually touches was not.
void main() {
  const board = Size(400, 300);
  late ui.Image image;
  late JigsawModule module;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // A real decoded image, because the board clips it per piece.
    final raw = img.Image(width: board.width.toInt(), height: board.height.toInt());
    img.fill(raw, color: img.ColorRgb8(120, 80, 160));
    final png = Uint8List.fromList(img.encodePng(raw));
    image = await decodeImageFromList(png);
  });

  setUp(() async {
    final db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    module = JigsawModule();
    module.bindShell(_StubShell(settings));
    addTearDown(db.close);
  });

  JigsawState freshState({int rows = 3, int cols = 4}) => JigsawState.fresh(
        imagePath: 'unused-in-this-test.jpg',
        thumbnailPath: null,
        imageWidth: board.width.toInt(),
        imageHeight: board.height.toInt(),
        cut: JigsawCut.fromSeed(2024, rows, cols),
        boardSize: board,
      );

  Future<GameSession> pumpBoard(
    WidgetTester tester,
    JigsawState state,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final session = GameSession(
      sessionId: 'j-ui',
      gameId: 'jigsaw',
      generatorVersion: JigsawModule.version,
      boardState: state,
    );

    await tester.pumpWidget(MaterialApp(
      theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
      home: Scaffold(
        // A real AppBar, because its height is exactly the kind of offset that
        // breaks coordinate maths between a tray and a board.
        appBar: AppBar(title: const Text('Jigsaw')),
        body: JigsawBoard(module: module, session: session, image: image),
      ),
    ));
    await tester.pumpAndSettle();
    return session;
  }

  /// Pinches the board open so there is somewhere to pan to.
  Future<void> zoomIn(WidgetTester tester, JigsawState state) async {
    final centre = tester.getCenter(find.byType(JigsawBoard));
    final a = await tester.startGesture(centre - const Offset(40, 0));
    final b = await tester.startGesture(centre + const Offset(40, 0));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await a.moveBy(const Offset(-40, 0));
      await b.moveBy(const Offset(40, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  /// Board-space point -> screen point, using the board's own transform.
  Offset toScreen(WidgetTester tester, JigsawState state, Offset boardPoint) {
    final painter = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(JigsawBoard),
        matching: find.byType(CustomPaint),
      ).first,
    );
    final box = tester.renderObject<RenderBox>(
      find.descendant(
        of: find.byType(JigsawBoard),
        matching: find.byType(CustomPaint),
      ).first,
    );
    final origin = box.localToGlobal(Offset.zero);
    // Read the transform the painter is actually using.
    final dynamic p = painter.painter;
    final double scale = p.scale as double;
    final Offset pan = p.pan as Offset;
    return origin + pan + boardPoint * scale;
  }

  testWidgets('the tray shows every piece and the board starts empty',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    expect(state.tray.length, 12);
    expect(state.placedCount, 0);
    expect(find.text('0/12'), findsOneWidget);
  });

  testWidgets('dragging a piece from the tray onto its home snaps it',
      (tester) async {
    final state = freshState();
    final session = await pumpBoard(tester, state);

    const index = 5;
    final trayItem = find.byType(CustomPaint).last;
    expect(trayItem, findsOneWidget);

    // Grab the piece where it sits in the tray...
    final from = tester.getCenter(_trayTileAt(tester, index));
    // ...and drop it where its home is on screen, centre-aligned.
    final cell = state.cellSize;
    final home = state.homeOf(index) + Offset(cell.width / 2, cell.height / 2);
    final to = toScreen(tester, state, home);

    final gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      state.pieces[index].placed,
      isTrue,
      reason: 'dropped on its home, so it must snap',
    );
    expect(state.pieces[index].position, state.homeOf(index));
    expect(state.tray, isNot(contains(index)));
    expect(session.isComplete, isFalse);
  });

  testWidgets('a piece dropped away from home stays where it was put',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    const index = 0;
    final from = tester.getCenter(_trayTileAt(tester, index));
    final cell = state.cellSize;
    // Deliberately far from home: bottom-right corner of the picture.
    final target = Offset(board.width - cell.width / 2, board.height - cell.height / 2);
    final to = toScreen(tester, state, target);

    final gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(state.pieces[index].placed, isFalse);
    expect(state.tray, isNot(contains(index)),
        reason: 'it left the tray and is now loose on the board');
    // §8: it must be where it was dropped, not snapped back or teleported.
    final expected = target - Offset(cell.width / 2, cell.height / 2);
    expect(
      (state.pieces[index].position - expected).distance,
      lessThan(2.0),
      reason: 'dropped at $expected but landed at ${state.pieces[index].position}',
    );
  });

  testWidgets('a loose piece can be picked up again off the board',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    const index = 3;
    final cell = state.cellSize;
    // Put it down loose, well away from home.
    state.tray.remove(index);
    state.pieces[index].position = const Offset(200, 200);
    await tester.pumpAndSettle();

    final grabAt = toScreen(
      tester,
      state,
      const Offset(200, 200) + Offset(cell.width / 2, cell.height / 2),
    );
    final home = state.homeOf(index) + Offset(cell.width / 2, cell.height / 2);

    final gesture = await tester.startGesture(grabAt);
    await tester.pump();
    await gesture.moveTo(toScreen(tester, state, home));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(state.pieces[index].placed, isTrue,
        reason: 'a loose piece must be draggable, not stuck');
  });

  testWidgets('completing the last piece marks the session complete',
      (tester) async {
    final state = freshState(rows: 2, cols: 2);
    final session = await pumpBoard(tester, state);

    // Place three directly, then drag the last one through the UI.
    for (final i in [0, 1, 2]) {
      state.dropOnBoard(i, state.homeOf(i));
    }
    // Notify like the real board does, so the tray rebuilds before we reach
    // into it; otherwise the test is dragging a stale widget.
    session.markChanged();
    await tester.pumpAndSettle();
    expect(session.isComplete, isFalse);

    const last = 3;
    final cell = state.cellSize;
    final from = tester.getCenter(_trayTileAt(tester, last));
    final to = toScreen(
      tester,
      state,
      state.homeOf(last) + Offset(cell.width / 2, cell.height / 2),
    );

    final gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(state.isSolved, isTrue);
    expect(session.isComplete, isTrue);
  });

  testWidgets('the edges filter narrows the tray without losing pieces',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    final before = [...state.tray];
    await tester.tap(find.text('Edges'));
    await tester.pumpAndSettle();

    expect(state.edgesOnly, isTrue);
    expect(state.trayVisible.length, lessThan(before.length));
    expect(state.tray, before, reason: 'filtering must not reorder the tray');

    await tester.tap(find.text('Edges'));
    await tester.pumpAndSettle();
    expect(state.edgesOnly, isFalse);
    expect(state.trayVisible.length, before.length);
  });

  testWidgets('once zoomed in, dragging empty board space pans the view',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);
    await zoomIn(tester, state);

    final before = _transformOf(tester);
    // The middle of the play surface. Zoomed this far in, most of the board
    // is off-screen, so a board-space point is no use here — and every piece
    // is still in the tray, so nothing is under it.
    final empty = tester.getRect(_surface).center;
    final gesture = await tester.startGesture(empty);
    await tester.pump();
    await gesture.moveBy(const Offset(60, 40));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final after = _transformOf(tester);
    expect(after.scale, before.scale, reason: 'a one-finger drag must not zoom');
    expect((after.pan - before.pan).distance, greaterThan(50),
        reason: 'the view should have moved with the finger');
    expect(state.placedCount, 0);
    expect(state.tray.length, 12, reason: 'no piece was disturbed');
  });

  testWidgets('pinching zooms in, and never shrinks below the opening size',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    final opening = _transformOf(tester).scale;
    final centre = toScreen(tester, state, const Offset(200, 150));

    // Fingers apart: zoom in.
    final a = await tester.startGesture(centre - const Offset(40, 0));
    final b = await tester.startGesture(centre + const Offset(40, 0));
    await tester.pump();
    await a.moveBy(const Offset(-80, 0));
    await b.moveBy(const Offset(80, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();

    final zoomedIn = _transformOf(tester).scale;
    expect(zoomedIn, greaterThan(opening));
    expect(zoomedIn, lessThanOrEqualTo(opening * 6.0 + 0.001));

    // Fingers together, hard: it must stop at the size it opened at.
    final c = await tester.startGesture(centre - const Offset(120, 0));
    final d = await tester.startGesture(centre + const Offset(120, 0));
    await tester.pump();
    await c.moveBy(const Offset(115, 0));
    await d.moveBy(const Offset(-115, 0));
    await tester.pump();
    await c.up();
    await d.up();
    await tester.pumpAndSettle();

    expect(
      _transformOf(tester).scale,
      greaterThanOrEqualTo(opening - 0.001),
      reason: 'the fitted opening size is the floor; there is no zooming out',
    );
    expect(state.tray.length, 12, reason: 'pinching must not move pieces');
  });

  testWidgets('zooming does not break where a dropped piece lands',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    // Zoom in first, then drop a piece on its home. The coordinate maths has to
    // survive a non-default transform, which is exactly what broke before.
    final centre = toScreen(tester, state, const Offset(200, 150));
    final a = await tester.startGesture(centre - const Offset(30, 0));
    final b = await tester.startGesture(centre + const Offset(30, 0));
    await tester.pump();
    await a.moveBy(const Offset(-45, 0));
    await b.moveBy(const Offset(45, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();

    const index = 6;
    final cell = state.cellSize;
    final from = tester.getCenter(_trayTileAt(tester, index));
    final to = toScreen(
      tester,
      state,
      state.homeOf(index) + Offset(cell.width / 2, cell.height / 2),
    );

    final gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(state.pieces[index].placed, isTrue,
        reason: 'snapping must still work when the board is zoomed');
    expect(state.pieces[index].position, state.homeOf(index));
  });

  testWidgets('at the opening size the board cannot be dragged around',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    final before = _transformOf(tester);
    // Drag empty board space hard, in both directions.
    final empty = toScreen(tester, state, const Offset(20, 20));
    final gesture = await tester.startGesture(empty);
    await tester.pump();
    await gesture.moveBy(const Offset(120, 90));
    await tester.pump();
    await gesture.moveBy(const Offset(-260, -170));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final after = _transformOf(tester);
    expect(after.scale, before.scale);
    expect(
      (after.pan - before.pan).distance,
      lessThan(0.5),
      reason: 'a puzzle that already fits the screen has nowhere to go',
    );
  });

  testWidgets('dropping a piece on the drawer puts it back', (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    const index = 4;
    // Take it out to the board first.
    final from = tester.getCenter(_trayTileAt(tester, index));
    await tester.dragFrom(
      from,
      toScreen(tester, state, const Offset(300, 40)) - from,
    );
    await tester.pumpAndSettle();
    expect(state.tray, isNot(contains(index)));
    expect(state.pieces[index].placed, isFalse);

    // Now drag it back down onto the drawer.
    // The grab point became the piece's centre, so that is where it is now.
    final loose = toScreen(tester, state, const Offset(300, 40));
    final drawer = tester.getCenter(_trayTileAt(tester, 0));
    final gesture = await tester.startGesture(loose);
    await tester.pump();
    await gesture.moveTo(drawer);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(
      state.tray,
      contains(index),
      reason: 'it must land in the drawer, not slide behind it',
    );
  });

  testWidgets('preview cycles through full, guide, and off', (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);
    expect(state.preview, PreviewMode.off);

    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(state.preview, PreviewMode.full);
    expect(find.text('Full'), findsOneWidget);

    await tester.tap(find.text('Full'));
    await tester.pumpAndSettle();
    expect(state.preview, PreviewMode.guide);
    expect(find.text('Guide'), findsOneWidget);

    await tester.tap(find.text('Guide'));
    await tester.pumpAndSettle();
    expect(state.preview, PreviewMode.off);
  });

  testWidgets('the full picture suspends placing, the guide does not',
      (tester) async {
    final state = freshState();
    await pumpBoard(tester, state);

    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(state.preview, PreviewMode.full);
    expect(find.textContaining('Showing the full picture'), findsOneWidget);

    const index = 2;
    final cell = state.cellSize;
    // The tray tile is gone while the full picture is up, so drag from where
    // the board is instead; either way nothing should move.
    final before = state.placedCount;
    final gesture = await tester.startGesture(
      toScreen(tester, state, const Offset(10, 10)),
    );
    await tester.pump();
    await gesture.moveTo(toScreen(
      tester,
      state,
      state.homeOf(index) + Offset(cell.width / 2, cell.height / 2),
    ));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(state.placedCount, before, reason: 'nothing may be placed');

    // Step on to the guide and the tray comes back.
    await tester.tap(find.text('Full'));
    await tester.pumpAndSettle();
    expect(state.preview, PreviewMode.guide);
    expect(_trayTileAt(tester, index), findsOneWidget);
  });
}

/// Reads the transform the board painter is currently using.
({double scale, Offset pan}) _transformOf(WidgetTester tester) {
  final painter = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(JigsawBoard),
      matching: find.byType(CustomPaint),
    ).first,
  );
  final dynamic p = painter.painter;
  return (scale: p.scale as double, pan: p.pan as Offset);
}

/// The board's own paint surface — the part that pans and zooms.
final Finder _surface = find
    .descendant(
      of: find.byType(JigsawBoard),
      matching: find.byType(CustomPaint),
    )
    .first;

/// Finds the tray tile for a given piece index by walking the tray's list.
Finder _trayTileAt(WidgetTester tester, int index) {
  return find.byKey(ValueKey('jigsaw-tray-$index'));
}

/// Minimal ShellAccess: the board only reads settings.
class _StubShell implements ShellAccess {
  final SettingsStore settings;

  _StubShell(this.settings);

  @override
  Future<List<SavedSession>> savedSessions(String gameId) async => const [];

  @override
  Future<void> persist(GameModule module, GameSession session) async {}

  @override
  Future<GameSession?> restoreSession(GameModule module, String id) async =>
      null;

  @override
  Future<void> discardSession(String sessionId) async {}

  @override
  T settingValue<T>(String gameId, GameSetting setting) =>
      settings.gameSetting<T>(gameId, setting);

  @override
  Future<void> setSettingValue(
    String gameId,
    GameSetting setting,
    Object? value,
  ) =>
      settings.setGameSetting(gameId, setting, value);
}
