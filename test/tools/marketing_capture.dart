import 'dart:io';
import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
import 'package:puzzle_app/games/kakuro/kakuro_generator.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_generator.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_solver.dart';
import 'package:puzzle_app/games/nonogram/nonogram_generator.dart';
import 'package:puzzle_app/games/nonogram/nonogram_solver.dart' show Cell;
import 'package:puzzle_app/games/sudoku/sudoku_generator.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/level_launcher.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/ui/widgets/how_to_play.dart';

import '../golden_capture_test.dart' show loadRealFonts;

/// Presentable screenshots, written straight to a folder for the user.
///
/// Not an assertion suite and not goldens: this stages each board so it looks
/// like a game somebody is part-way through, then writes a PNG. A fresh empty
/// grid is an honest screenshot and a poor advertisement — nothing in it shows
/// what the game does.
///
/// Deliberately NOT named `*_test.dart`: it writes PNGs into the user's
/// Downloads folder, which is not something an ordinary `flutter test` run
/// should do. Run it explicitly:
///
///   flutter test test/tools/marketing_capture.dart
void main() {
  const outDir = r'C:\Users\cwjoh\Downloads\Puzzle App Screenshots';

  // 3x, so the images are 1125x2436 — enough for a store listing rather than
  // just a phone-sized preview.
  const pixelRatio = 3.0;

  late AppDatabase db;
  late AppServices services;

  setUpAll(() async {
    await loadRealFonts();
    Directory(outDir).createSync(recursive: true);
  });

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };
  final wordlists = {
    for (final name in ['words.txt', 'blocklist.txt'])
      'assets/wordlist/$name': File('assets/wordlist/$name').readAsStringSync(),
  };
  final corpus = File('assets/cryptogram_texts/texts.json').readAsStringSync();

  setUp(() async {
    WordSearchModule.debugAssetReader = (p) async => wordlists[p]!;
    CryptogramModule.debugAssetReader = (_) async => corpus;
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
        readAsset: (p) async => manifests[p] ?? (throw StateError('no $p')),
      ),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
  });

  tearDown(() {
    WordSearchModule.debugAssetReader = null;
    CryptogramModule.debugAssetReader = null;
    return db.close();
  });

  final shotKey = GlobalKey();

  /// The app's chrome around one screen, without going through PuzzleApp —
  /// which owns its own routing. Same theme the app builds.
  Widget wrap(Widget child) => ServicesScope(
        services: services,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
          home: child,
        ),
      );

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double height = 812,
  }) async {
    tester.view.physicalSize = Size(375 * pixelRatio, height * pixelRatio);
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(key: shotKey, child: child));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester, String name) async {
    final boundary =
        shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late final ui.Image image;
    late final ByteData? png;
    await tester.runAsync(() async {
      image = await boundary.toImage(pixelRatio: pixelRatio);
      png = await image.toByteData(format: ui.ImageByteFormat.png);
    });
    File('$outDir${Platform.pathSeparator}$name.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote $name.png  ${image.width}x${image.height}');
  }

  /// A board, wrapped the way the app wraps it.
  Future<GameSession> openBoard(
    WidgetTester tester,
    LadderModule module, {
    int tierIndex = 0,
    int level = 0,
  }) async {
    final launched = await LevelLauncher(services)
        .launch(module, module.tiers[tierIndex].id, level);
    await pump(
      tester,
      wrap(PlayScreen(
        module: module,
        session: launched.session,
        par: launched.par,
      )),
    );
    return launched.session;
  }

  testWidgets('01 home', (tester) async {
    await pump(tester, PuzzleApp(services: services));
    await save(tester, '01-home');
  });

  testWidgets('01b home, all seven', (tester) async {
    // A phone screen holds five and a half tiles. This one is taller than any
    // handset on purpose: the ask was a picture of the whole shelf.
    await pump(tester, PuzzleApp(services: services), height: 1010);
    await save(tester, '01b-home-all-games');
  });

  testWidgets('02 sudoku', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'sudoku');
    final session = await openBoard(tester, module);
    final s = session.boardState as SudokuState;

    final blanks = [for (var i = 0; i < 81; i++) if (s.givens[i] == 0) i];
    for (final i in blanks.take(blanks.length ~/ 2)) {
      s.values[i] = s.solution[i];
    }
    // Select a filled cell so the matching-digit highlight is on show.
    s.selected = blanks.first;
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '02-sudoku');
  });

  testWidgets('03 word search', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'wordsearch');
    final session = await openBoard(tester, module, tierIndex: 1);
    final s = session.boardState as WordSearchState;
    s.found.addAll([0, 1, 2, 3]);
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '03-wordsearch');
  });

  testWidgets('04 minesweeper', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'minesweeper');
    final session = await openBoard(tester, module, tierIndex: 1);
    final s = session.boardState as MinesweeperState;
    s.beginAt(s.opening);
    // Open a good chunk of the board, then flag what is obvious.
    for (var i = 0; i < s.mines.length; i++) {
      if (!s.mines[i] && i % 3 == 0) {
        MinesweeperSolver.reveal(s.board, i, s.known);
      }
    }
    var flags = 0;
    for (var i = 0; i < s.mines.length && flags < 8; i++) {
      if (s.mines[i] && s.known[i] != Known.revealed) {
        s.flags.add(i);
        flags++;
      }
    }
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '04-minesweeper');
  });

  testWidgets('05 nonogram', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'nonogram');
    final session = await openBoard(tester, module, tierIndex: 1);
    final s = session.boardState as NonogramState;
    for (var i = 0; i < s.marks.length; i++) {
      if (i % 5 == 0 || (i % 7 == 0 && s.solution[i])) {
        s.marks[i] = s.solution[i] ? Cell.filled : Cell.empty;
      }
    }
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '05-nonogram');
  });

  testWidgets('06 kakuro', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'kakuro');
    final session = await openBoard(tester, module, tierIndex: 1);
    final s = session.boardState as KakuroState;
    var filled = 0;
    for (var i = 0; i < s.values.length; i++) {
      if (s.black[i]) continue;
      if (filled++ % 2 == 0) s.values[i] = s.solution[i];
    }
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '06-kakuro');
  });

  testWidgets('07 cryptogram', (tester) async {
    final module = installedModules.whereType<LadderModule>()
        .firstWhere((m) => m.id == 'cryptogram');
    final session = await openBoard(tester, module);
    final s = session.boardState as CryptogramState;
    // Crack a handful of the commonest letters.
    for (final plain in ['e', 't', 'a', 'o', 'n', 'r']) {
      for (var i = 0; i < s.plainText.length; i++) {
        if (s.plainText[i] == plain) {
          s.guesses[s.cipherText[i]] = plain;
          break;
        }
      }
    }
    session.markChanged();
    await tester.pumpAndSettle();
    await save(tester, '07-cryptogram');
  });

  testWidgets('08 how to play', (tester) async {
    final module = installedModules.firstWhere((m) => m.id == 'kakuro');
    await pump(
      tester,
      wrap(Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showHowToPlay(context, module),
              child: const Text('open'),
            ),
          ),
        ),
      )),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await save(tester, '08-how-to-play');
  });
}
