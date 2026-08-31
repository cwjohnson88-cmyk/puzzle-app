import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:math' show Random;

import 'package:puzzle_app/games/connectfour/connectfour_board.dart';
import 'package:puzzle_app/games/connectfour/connectfour_match.dart';
import 'package:puzzle_app/games/connectfour/connectfour_module.dart';
import 'package:puzzle_app/games/othello/othello_board.dart';
import 'package:puzzle_app/games/othello/othello_match.dart';
import 'package:puzzle_app/games/othello/othello_module.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_board.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_generator.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_solver.dart';
import 'package:puzzle_app/games/nonogram/nonogram_board.dart';
import 'package:puzzle_app/games/nonogram/nonogram_generator.dart';
import 'package:puzzle_app/games/nonogram/nonogram_solver.dart';
import 'package:puzzle_app/games/sudoku/sudoku_board.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_board.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_module.dart';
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
import 'package:puzzle_app/shell/session/game_controller.dart';
import 'package:puzzle_app/shell/session/level_launcher.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/theme/tokens.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';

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
/// looks.
///
/// `Type.family` is no longer null, so the family the app actually sets has to
/// be loaded here too, straight off disk from `assets/fonts/`. Without it every
/// capture in this file would go back to drawing black bars — `ThemeData`
/// applies `Type.family` to the whole app, so it is not just the styled text
/// that would be lost. Roboto stays loaded as the fallback face for any glyph
/// the bundled family does not carry, which is what the engine does in
/// production too.
/// Joins path segments with the platform separator.
///
/// Deliberately hand-rolled: `package:path` is a transitive dependency here,
/// not a declared one, and this file is not worth adding a pubspec entry for.
String _join(String first, List<String> rest) =>
    [first, ...rest].join(Platform.pathSeparator);

/// The parent directory of [path], for both separator styles.
String _dirname(String path) {
  final i = path.lastIndexOf(RegExp(r'[/\\]'));
  return i <= 0 ? path : path.substring(0, i);
}

Future<void> loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      _dirname(_dirname(Platform.resolvedExecutable));
  final dir = Directory(
      _join(root, ['bin', 'cache', 'artifacts', 'material_fonts']));
  if (!dir.existsSync()) {
    throw StateError(
      'Material fonts not found at ${dir.path}. Set FLUTTER_ROOT, or the '
      'captured goldens will render text as boxes.',
    );
  }

  Future<void> load(String family, String from, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(_join(from, [f]));
      if (!file.existsSync()) throw StateError('missing font ${file.path}');
      loader.addFont(
        file.readAsBytes().then((b) => ByteData.view(Uint8List.fromList(b).buffer)),
      );
    }
    await loader.load();
  }

  await load('Roboto', dir.path, [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
  ]);
  await load('MaterialIcons', dir.path, ['materialicons-regular.otf']);

  // The bundled family, read off disk rather than through `rootBundle`: asset
  // loads via the test binding never complete after the first `testWidgets`
  // case (see CLAUDE.md), and this has to be reliable in `setUpAll`. The three
  // weights and the family name must stay in step with pubspec.yaml.
  await load('PuzzleSans', _join('assets', ['fonts']), [
    'PuzzleSans-Regular.ttf',
    'PuzzleSans-Bold.ttf',
    'PuzzleSans-Black.ttf',
  ]);
}

void main() {
  late AppDatabase db;
  late AppServices services;

  setUpAll(loadRealFonts);

  final wordlists = {
    for (final name in ['words.txt', 'blocklist.txt'])
      'assets/wordlist/$name':
          File(_join('assets', ['wordlist', name])).readAsStringSync(),
  };

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };

  // The play clock is a real stopwatch, so every capture that shows it — the
  // app-bar timer, the completion sheet's time stat — would otherwise record
  // how long this harness took rather than anything about the design. Pinned
  // at zero the boards read 00:00, which is what they already showed; the two
  // completion captures pin their own value below.
  setUp(() async {
    GameController.debugElapsedOverride = Duration.zero;
    // Word Search reads its word lists through rootBundle. A widget test runs
    // in a fake-async zone, so real I/O never completes inside it — the board
    // simply never opened, and the capture sat on the level select. Served
    // from memory, read synchronously up front, exactly as the manifests are.
    WordSearchModule.debugAssetReader = (path) async =>
        wordlists[path] ?? (throw StateError('no word list'));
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

  tearDown(() {
    GameController.debugElapsedOverride = null;
    WordSearchModule.debugAssetReader = null;
    return db.close();
  });

  /// A finished puzzle that took no time at all is a misleading screenshot, so
  /// the completion captures pin a small, plausible duration instead of zero.
  /// It stays well under par, which keeps the accolade and the star count the
  /// same as the captures these replace.
  const completionTime = Duration(seconds: 2);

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

  /// Taps a game's home tile, scrolling it into view first. On a phone the
  /// later games sit below the fold — and the lazy grid builds a tile just past
  /// the fold without it being *visible*, so `find` succeeds while the tile's
  /// centre is off-screen and the tap misses. ensureVisible covers that case;
  /// scrollUntilVisible covers a tile not built at all.
  Future<void> openGame(WidgetTester tester, String name) async {
    final tile = find.text(name);
    if (tile.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        tile,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  Future<void> openSudokuLevelOne(WidgetTester tester) async {
    await tester.tap(find.text('Sudoku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
  }

  /// Plays the level out through the real input path. Writing straight into
  /// `values` never trips the controller tick that GameScaffold watches, so the
  /// celebration simply never appears — the completion flow has to actually run.
  Future<void> solveEveryCell(WidgetTester tester) async {
    final state = stateOf(tester);
    for (var i = 0; i < 81; i++) {
      if (state.givens[i] != 0) continue;
      await tester.tap(find.byKey(ValueKey('sudoku-cell-$i')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('sudoku-pad-${state.solution[i]}')));
      await tester.pump();
    }
  }

  /// Pumps only until the celebration has mounted, leaving its 2.8 s timeline
  /// at t = 0 so a caller can advance to the exact frame it wants.
  /// `pumpAndSettle` runs the whole thing and only ever yields the settled
  /// state, which is why the mid-animation capture needs this instead.
  Future<void> awaitCelebration(WidgetTester tester) async {
    for (var i = 0; i < 40 && find.text('Solved').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Solved'), findsOneWidget,
        reason: 'the completion celebration is the thing being captured');
  }

  // The hardest tier of every ladder game, at phone size.
  //
  // Everything above opens level 1 of the easiest tier — the smallest board
  // each game has. Layout breaks at the other end: a 20x20 nonogram, an 11x11
  // kakuro, the longest cryptogram text. Built straight through LevelLauncher
  // rather than by tapping, because those tiers are locked.
  for (final module in installedModules.whereType<LadderModule>()) {
    testWidgets('${module.id} hardest tier — light', (tester) async {
      tester.view.physicalSize = const Size(750, 1624);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final tier = module.tiers.last;
      final launched =
          await LevelLauncher(services).launch(module, tier.id, 0);

      await tester.pumpWidget(ServicesScope(
        services: services,
        child: MaterialApp(
          theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
          home: PlayScreen(
            module: module,
            session: launched.session,
            par: launched.par,
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(PlayScreen),
        matchesGoldenFile('goldens/hardest_${module.id}.png'),
      );
    });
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

    // Selecting a cell that holds a digit should light every other cell
    // holding that digit. The mid-play capture selects a BLANK cell, so it
    // never showed this.
    testWidgets('sudoku same-digit highlight — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);
      final state = stateOf(tester);
      final withDigit =
          [for (var i = 0; i < 81; i++) if (state.values[i] != 0) i].first;
      await tester.tap(find.byKey(ValueKey('sudoku-cell-$withDigit')));
      await tester.pumpAndSettle();
      await shoot(tester, 'sudoku_samedigit_$mode');
    });

    testWidgets('how to play — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Minesweeper');
      await tester.tap(find.byKey(const ValueKey('level-select-rules')));
      await tester.pumpAndSettle();
      expect(find.textContaining('How to play'), findsOneWidget);
      await shoot(tester, 'howtoplay_$mode');
    });

    testWidgets('completion sheet — $mode', (tester) async {
      GameController.debugElapsedOverride = completionTime;
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);
      await solveEveryCell(tester);
      await tester.pumpAndSettle();

      expect(find.text('Solved'), findsOneWidget,
          reason: 'the completion sheet is the thing being captured');
      await shoot(tester, 'completion_$mode');
    });

    // The four games that never had a visual pass. Captured fresh, at phone
    // size, through the real home screen — the same rig that caught every
    // layout defect this project has shipped.
    for (final game in ['Kakuro', 'Minesweeper', 'Nonogram', 'Word Search']) {
      testWidgets('${game.toLowerCase()} board, fresh — $mode', (tester) async {
        await pumpPhone(tester, dark: dark);
        await openGame(tester, game);
        await tester.tap(find.text('1'));
        await tester.pumpAndSettle();
        expect(find.byType(PlayScreen), findsOneWidget,
            reason: 'the capture is worthless if it never reached the board');
        await shoot(
          tester,
          '${game.toLowerCase().replaceAll(' ', '')}_fresh_$mode',
        );
      });
    }

    testWidgets('cryptogram board, fresh — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Cryptogram');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      await shoot(tester, 'cryptogram_fresh_$mode');
    });

    // Mid-play, which is where a board actually lives. A fresh grid hides
    // everything: found-word highlighting, crosses, flags, a wrong guess.
    testWidgets('nonogram mid-play — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Nonogram');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();

      final board = tester.widget<NonogramBoard>(find.byType(NonogramBoard));
      final state = board.session.boardState as NonogramState;
      for (var i = 0; i < state.marks.length; i++) {
        if (i % 3 == 0) {
          state.marks[i] = state.solution[i] ? Cell.filled : Cell.empty;
        }
      }
      // One square filled that does not belong — the case the board used to
      // count against the player and never show.
      state.marks[[
        for (var i = 0; i < state.solution.length; i++)
          if (!state.solution[i]) i,
      ].last] = Cell.filled;
      board.session.markChanged();
      await tester.pumpAndSettle();
      await shoot(tester, 'nonogram_midplay_$mode');
    });

    testWidgets('minesweeper mid-play — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Minesweeper');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();

      final board =
          tester.widget<MinesweeperBoard>(find.byType(MinesweeperBoard));
      final state = board.session.boardState as MinesweeperState;
      // A few flags, one of them wrong — a real board always has one.
      var flagged = 0;
      for (var i = 0; i < state.mines.length && flagged < 4; i++) {
        if (state.mines[i] && state.known[i] != Known.revealed) {
          state.flags.add(i);
          flagged++;
        }
      }
      for (var i = 0; i < state.mines.length; i++) {
        if (!state.mines[i] && state.known[i] != Known.revealed) {
          state.flags.add(i);
          break;
        }
      }
      board.session.markChanged();
      await tester.pumpAndSettle();
      await shoot(tester, 'minesweeper_midplay_$mode');
    });

    testWidgets('minesweeper game over — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Minesweeper');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();

      final board =
          tester.widget<MinesweeperBoard>(find.byType(MinesweeperBoard));
      final state = board.session.boardState as MinesweeperState;
      // Break ground, then walk into a mine.
      await tester.tap(find.byKey(ValueKey('mine-cell-${state.opening}')));
      await tester.pumpAndSettle();
      final mine = state.mines.indexOf(true);
      await tester.tap(find.byKey(ValueKey('mine-cell-$mine')));
      await tester.pumpAndSettle();

      await shoot(tester, 'minesweeper_gameover_$mode');
    });

    testWidgets('word search mid-play — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Word Search');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();

      final board =
          tester.widget<WordSearchBoard>(find.byType(WordSearchBoard));
      final state = board.session.boardState as WordSearchState;
      state.found.addAll([0, 1, 2]);
      board.session.markChanged();
      await tester.pumpAndSettle();
      await shoot(tester, 'wordsearch_midplay_$mode');
    });

    testWidgets('connect four lobby — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Connect Four');
      expect(find.text('Two players'), findsOneWidget,
          reason: 'the lobby is the thing being captured');
      await shoot(tester, 'connectfour_lobby_$mode');
    });

    // The whole match screen: rose app bar, score line, board, and the turn
    // pill. Pass-and-play, played a few moves in, so the chrome shows real
    // state rather than an opening position.
    testWidgets('connect four match — $mode', (tester) async {
      await services.settings.set(
          SettingsStore.kThemeMode, dark ? 'dark' : 'light');
      tester.view.physicalSize = const Size(750, 1624);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final module = installedModules.whereType<ConnectFourModule>().first;
      await tester.pumpWidget(ServicesScope(
        services: services,
        child: MaterialApp(
          theme: dark
              ? darkTheme(darkTokens(const Color(0xFF2F55C4)).accent)
              : lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ConnectFourMatch(module: module, mode: C4Mode.pass),
        ),
      ));
      await tester.pumpAndSettle();

      // Drop a handful of coins through the real tap path.
      final rect = tester.getRect(find.byType(ConnectFourBoard));
      final cellW = rect.width / kC4Cols;
      for (final col in [3, 3, 2, 4]) {
        await tester.tapAt(
            Offset(rect.left + (col + 0.5) * cellW, rect.center.dy));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await expectLater(find.byType(ConnectFourMatch),
          matchesGoldenFile('goldens/connectfour_match_$mode.png'));
    });

    // The board itself, driven straight rather than through a live match: a
    // played position that ends on a diagonal win, so the capture shows both
    // coin colours, the empty windows and the winning-line glow at once.
    testWidgets('connect four board — $mode', (tester) async {
      tester.view.physicalSize = const Size(750, 900);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final state = ConnectFourState.fresh();
      for (final c in [0, 1, 1, 2, 3, 2, 2, 3, 4, 3, 3]) {
        state.drop(c);
      }

      final theme = dark
          ? darkTheme(darkTokens(const Color(0xFF2F55C4)).accent)
          : lightTheme(darkTokens(const Color(0xFF2F55C4)).accent);
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Builder(builder: (context) {
          final t = PuzzleTokens.of(context);
          return Scaffold(
            backgroundColor: t.surface,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: kC4Cols / kC4Rows,
                  child: ConnectFourBoard(
                    state: state,
                    boardColor:
                        ConnectFourModule.boardColourByName('Classic').color,
                    coinOne: ConnectFourModule.coinColourByName('Red').color,
                    coinTwo: ConnectFourModule.coinColourByName('Gold').color,
                    interactive: false,
                    winPulse: 1,
                    onColumnTap: (_) {},
                  ),
                ),
              ),
            ),
          );
        }),
      ));
      await tester.pumpAndSettle();
      await expectLater(find.byType(ConnectFourBoard),
          matchesGoldenFile('goldens/connectfour_board_$mode.png'));
    });

    testWidgets('othello lobby — $mode', (tester) async {
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Othello');
      expect(find.text('Two players'), findsOneWidget,
          reason: 'the lobby is the thing being captured');
      await shoot(tester, 'othello_lobby_$mode');
    });

    // The board mid-game: felt, discs of both colours, legal-move hints and the
    // last-move marker. Driven straight, ~14 random moves in.
    testWidgets('othello board — $mode', (tester) async {
      tester.view.physicalSize = const Size(760, 820);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final s = OthelloState.fresh();
      final rng = Random(5);
      for (var i = 0; i < 14 && s.isPlaying; i++) {
        final m = s.legalMoves;
        s.play(m[rng.nextInt(m.length)]);
      }

      final theme = dark
          ? darkTheme(darkTokens(const Color(0xFF2F55C4)).accent)
          : lightTheme(darkTokens(const Color(0xFF2F55C4)).accent);
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Builder(builder: (context) {
          final t = PuzzleTokens.of(context);
          return Scaffold(
            backgroundColor: t.surface,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: OthelloBoard(
                    state: s,
                    feltColor: OthelloModule.feltColourByName('Green').color,
                    darkColor: OthelloModule.discColourByName('Black').color,
                    lightColor: OthelloModule.discColourByName('Ivory').color,
                    interactive: true,
                    showHints: true,
                    onTap: (_) {},
                  ),
                ),
              ),
            ),
          );
        }),
      ));
      await tester.pumpAndSettle();
      await expectLater(find.byType(OthelloBoard),
          matchesGoldenFile('goldens/othello_board_$mode.png'));
    });

    // The whole match screen (pass-and-play, opening position): teal app bar,
    // score line, felt board with hints, and the turn pill.
    testWidgets('othello match — $mode', (tester) async {
      await services.settings.set(
          SettingsStore.kThemeMode, dark ? 'dark' : 'light');
      tester.view.physicalSize = const Size(750, 1624);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      final module = installedModules.whereType<OthelloModule>().first;
      await tester.pumpWidget(ServicesScope(
        services: services,
        child: MaterialApp(
          theme: dark
              ? darkTheme(darkTokens(const Color(0xFF2F55C4)).accent)
              : lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: OthelloMatch(module: module, mode: OthelloMode.pass),
        ),
      ));
      await tester.pumpAndSettle();
      await expectLater(find.byType(OthelloMatch),
          matchesGoldenFile('goldens/othello_match_$mode.png'));
    });

    // The "Tile size" setting at its largest, so the scale-up is visible.
    testWidgets('tile size, cryptogram larger — $mode', (tester) async {
      await services.settings
          .setGameSetting('cryptogram', tileSizeSetting, 'Larger');
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Cryptogram');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      await shoot(tester, 'tilesize_cryptogram_$mode');
    });

    testWidgets('tile size, minesweeper larger — $mode', (tester) async {
      await services.settings
          .setGameSetting('minesweeper', tileSizeSetting, 'Larger');
      await pumpPhone(tester, dark: dark);
      await openGame(tester, 'Minesweeper');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      await shoot(tester, 'tilesize_minesweeper_$mode');
    });

    // Sudoku offers only Normal + Large, and the larger digit must stay centred
    // in its box and never clip (the given clues exercise the same digit path).
    testWidgets('tile size, sudoku large — $mode', (tester) async {
      await services.settings.setGameSetting('sudoku', tileSizeSetting, 'Large');
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);
      await shoot(tester, 'tilesize_sudoku_$mode');
    });

    // §6 asks for the mid-star-pop frame as well as the settled one, and it is
    // the only capture that shows the stagger is real rather than three stars
    // arriving at once: at 900 ms star 1 is two thirds through its pop, star 2
    // has not started (920 ms) and the confetti is 500 ms into its fall.
    testWidgets('completion, mid star pop — $mode', (tester) async {
      GameController.debugElapsedOverride = completionTime;
      await pumpPhone(tester, dark: dark);
      await openSudokuLevelOne(tester);
      await solveEveryCell(tester);
      await awaitCelebration(tester);

      await tester.pump(const Duration(milliseconds: 900));
      await shoot(tester, 'completion_pop_$mode');
    });
  }
}
