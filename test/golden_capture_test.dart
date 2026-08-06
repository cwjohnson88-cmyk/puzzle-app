import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:puzzle_app/games/sudoku/sudoku_board.dart';
import 'package:puzzle_app/games/sudoku/sudoku_module.dart';
import 'package:puzzle_app/games/sudoku/sudoku_solver.dart';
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

/// Screenshot harness for the visual refinement pass.
///
/// This is not an assertion suite — it is the capture rig that produces the
/// "current build" half of every side-by-side comparison against the reference
/// apps. Run it with `--update-goldens` to refresh `test/goldens/*.png`; the
/// images are the artifact, and a human (or a critic sub-agent) reads them.
///
///   flutter test --update-goldens test/golden_capture_test.dart
///
/// Phone-sized on purpose: 375x812 logical at DPR 2. Every layout defect this
/// project has shipped was invisible at the desktop size the other UI tests use.
/// Real fonts, or the capture is worthless.
///
/// `flutter test` ships a test font that draws every glyph as a filled box, so
/// an un-prepared golden shows black bars where the words are and empty squares
/// where the icons are — fine for diffing, useless for judging how something
/// looks. These are the same faces the app gets on Android, where `Type.family`
/// being null resolves to Roboto.
Future<void> loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      p.dirname(p.dirname(Platform.resolvedExecutable));
  final dir = Directory(p.join(root, 'bin', 'cache', 'artifacts',
      'material_fonts'));
  if (!dir.existsSync()) {
    throw StateError(
      'Material fonts not found at ${dir.path}. Set FLUTTER_ROOT, or the '
      'captured goldens will render text as boxes.',
    );
  }

  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(p.join(dir.path, f));
      if (!file.existsSync()) throw StateError('missing font ${file.path}');
      loader.addFont(
        file.readAsBytes().then((b) => ByteData.view(Uint8List.fromList(b).buffer)),
      );
    }
    await loader.load();
  }

  await load('Roboto', [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
  ]);
  await load('MaterialIcons', ['materialicons-regular.otf']);
}

void main() {
  late AppDatabase db;
  late AppServices services;

  setUpAll(loadRealFonts);

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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
      manifests: SeedManifestLoader(
        readAsset: (path) async =>
            manifests[path] ?? (throw StateError('no manifest for $path')),
      ),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
  });

  tearDown(() => db.close());

  Future<void> pumpPhone(WidgetTester tester, {required bool dark}) async {
    await services.settings.set(
      SettingsStore.kThemeMode,
      dark ? 'dark' : 'light',
    );
    tester.view.physicalSize = const Size(750, 1624);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PuzzleApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    await expectLater(
      find.byType(PuzzleApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  SudokuState stateOf(WidgetTester tester) =>
      tester.widget<SudokuBoard>(find.byType(SudokuBoard)).session.boardState
          as SudokuState;

  Future<void> openSudokuLevelOne(WidgetTester tester) async {
    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('home — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await shoot(tester, 'home_$mode');
    });

    testWidgets('level select — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await tester.tap(find.text('Sudoku'));
      await tester.pumpAndSettle();
      await shoot(tester, 'levelselect_$mode');
    });

    testWidgets('sudoku board, fresh — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);
      await shoot(tester, 'sudoku_fresh_$mode');
    });

    testWidgets('sudoku board, mid-play with a mistake — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);

      final state = stateOf(tester);

      // Fill roughly a third of the blanks correctly, so the board looks like a
      // game in progress rather than an opening position.
      final blanks = [
        for (var i = 0; i < 81; i++)
          if (state.givens[i] == 0) i,
      ];
      for (final cell in blanks.take(blanks.length ~/ 3)) {
        state.values[cell] = state.solution[cell];
      }

      // One wrong digit that does not duplicate anything — the case the
      // red-means-wrong fix exists for.
      int? wrongCell;
      int? wrongDigit;
      for (final i in blanks.skip(blanks.length ~/ 3)) {
        for (var d = 1; d <= 9; d++) {
          if (d == state.solution[i]) continue;
          if (peers[i].any((p) => state.values[p] == d)) continue;
          wrongCell = i;
          wrongDigit = d;
          break;
        }
        if (wrongCell != null) break;
      }
      if (wrongCell != null) state.values[wrongCell] = wrongDigit!;

      // Select a cell so the highlight treatment is visible.
      state.selected = blanks.last;
      tester
          .widget<SudokuBoard>(find.byType(SudokuBoard))
          .session
          .markChanged();
      await tester.pumpAndSettle();

      await shoot(tester, 'sudoku_midplay_$mode');
    });

    testWidgets('completion sheet — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);

      // Solved through the real input path. Writing straight into `values`
      // never trips the controller tick that GameScaffold watches, so the sheet
      // simply never appears — the completion flow has to actually run.
      final state = stateOf(tester);
      for (var i = 0; i < 81; i++) {
        if (state.givens[i] != 0) continue;
        await tester.tap(find.byKey(ValueKey('sudoku-cell-$i')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('sudoku-pad-${state.solution[i]}')));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.text('Solved'), findsOneWidget,
          reason: 'the completion sheet is the thing being captured');
      await shoot(tester, 'completion_$mode');
    });
  }
}
