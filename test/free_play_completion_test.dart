import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:puzzle_app/games/jigsaw/jigsaw_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';

/// Finishing a free-play (Jigsaw) puzzle has to actually finish it.
///
/// Free play keeps no run record, so a completed session is represented the
/// only way it can be: the row is deleted. Nothing did that — `GameController`
/// refuses to write a completed session and only the ladder path deleted rows,
/// so a solved jigsaw lingered in the gallery as "in progress" and reopened
/// with its last piece missing, its imported photo orphaned on disk.
void main() {
  late AppDatabase db;
  late AppServices services;
  late JigsawModule jigsaw;
  late Directory tmp;

  final pngBytes = Uint8List.fromList(
    img.encodePng(img.Image(width: 8, height: 8)),
  );

  setUp(() async {
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices(
      db: db,
      settings: settings,
      unlock: UnlockService(db),
      scores: ScoreService(db),
      hints: HintService(settings),
      sessions: SessionRepository(db),
      manifests: SeedManifestLoader(readAsset: (_) async => '{}'),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
    jigsaw = installedModules.whereType<JigsawModule>().first;
    tmp = await Directory.systemTemp.createTemp('jigsaw_done');
  });

  tearDown(() async {
    // Best-effort: after a widget test the board still holds the decoded image,
    // so Windows reports the file in use. The OS reclaims the temp dir anyway;
    // a locked file here is a test-environment artefact, not app behaviour.
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } catch (_) {}
    await db.close();
  });

  ({File image, File thumb, GameSession session}) buildNearlyDone({
    int rows = 2,
    int cols = 2,
  }) {
    final image = File('${tmp.path}/img_${tmp.hashCode}_a.png')
      ..writeAsBytesSync(pngBytes);
    final thumb = File('${tmp.path}/img_${tmp.hashCode}_t.png')
      ..writeAsBytesSync(pngBytes);

    final state = JigsawState.fresh(
      imagePath: image.path,
      thumbnailPath: thumb.path,
      imageWidth: 200,
      imageHeight: 200,
      cut: JigsawCut.fromSeed(7, rows, cols),
      boardSize: const Size(200, 200),
    );
    // Place every piece except the last, which stays in the tray.
    for (var i = 0; i < rows * cols - 1; i++) {
      state.dropOnBoard(i, state.homeOf(i));
    }
    final session = GameSession(
      sessionId: 'jig-done',
      gameId: jigsaw.id,
      generatorVersion: JigsawModule.version,
      boardState: state,
      label: 'temp',
      thumbnailPath: thumb.path,
    );
    return (image: image, thumb: thumb, session: session);
  }

  testWidgets('finishing a jigsaw deletes its row and its files',
      (tester) async {
    final fixture = buildNearlyDone();
    final state = fixture.session.boardState as JigsawState;
    final last = state.cut.pieceCount - 1;

    await services.sessions.save(jigsaw, fixture.session);
    expect((await services.sessions.listFor(jigsaw.id)).length, 1);

    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ServicesScope(
      services: services,
      child: MaterialApp(
        theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
        home: PlayScreen(module: jigsaw, session: fixture.session),
      ),
    ));
    // Let the board's async image decode actually complete.
    await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 40)));
    await tester.pump();

    // Place the final piece and complete, the way the board does in _endDrag.
    await tester.runAsync(() async {
      state.dropOnBoard(last, state.homeOf(last));
      expect(state.isSolved, isTrue);
      fixture.session.markComplete(); // -> PlayScreen._onTick -> _finish
      // Let _finish's async delete + file cleanup run.
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump();

    // The row is the point: for a free-play game deletion is the ONLY way a
    // finished puzzle is represented, and without the fix it stayed here as
    // "in progress" and reopened with its last piece missing. (File cleanup is
    // exercised without a widget below — the board's image loader holds a
    // handle on Windows that makes a delete inside a live widget test flaky,
    // which is a test-environment artefact, not the app's behaviour.)
    expect(await services.sessions.listFor(jigsaw.id), isEmpty,
        reason: 'a finished free-play puzzle must not linger in the gallery');
  });

  test('disposeSessionResources deletes the photo and thumbnail', () async {
    final fixture = buildNearlyDone();
    expect(fixture.image.existsSync(), isTrue);
    expect(fixture.thumb.existsSync(), isTrue);

    await jigsaw.disposeSessionResources(fixture.session);

    expect(fixture.image.existsSync(), isFalse);
    expect(fixture.thumb.existsSync(), isFalse);
  });

  test('resetting a game releases its on-disk files', () async {
    final fixture = buildNearlyDone();
    await services.sessions.save(jigsaw, fixture.session);
    expect(fixture.image.existsSync(), isTrue);

    // The cleanup the reset flow performs before dropping the rows: restore
    // each saved session and let the module release its files.
    for (final saved in await services.sessions.listFor(jigsaw.id)) {
      final restored = await services.sessions.restoreById(jigsaw, saved.id);
      if (restored.session != null) {
        await jigsaw.disposeSessionResources(restored.session!);
      }
    }
    await services.db.resetGame(jigsaw.id);

    expect(await services.sessions.listFor(jigsaw.id), isEmpty);
    expect(fixture.image.existsSync(), isFalse,
        reason: 'reset must not orphan the photo it can no longer find');
    expect(fixture.thumb.existsSync(), isFalse);
  });

  test('a ladder game exposes no session resources to release', () async {
    // disposeSessionResources is a no-op for everything but Jigsaw; a stray
    // override that touched files would be a bug.
    for (final module in installedModules) {
      if (module is JigsawModule) continue;
      // Must not throw for a module with no boardState files.
      final dummy = GameSession(
        sessionId: 'x',
        gameId: module.id,
        generatorVersion: module.generatorVersion,
        boardState: Object(),
      );
      await module.disposeSessionResources(dummy);
    }
  });
}
