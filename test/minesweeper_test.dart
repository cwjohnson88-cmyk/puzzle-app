import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_generator.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_module.dart';
import 'package:puzzle_app/games/minesweeper/minesweeper_solver.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';

void main() {
  final gen = MinesweeperGenerator();

  group('board geometry', () {
    const board = Board(width: 4, height: 3, mines: []);

    test('corners have three neighbours, middles have eight', () {
      expect(board.neighbours(0).length, 3);
      expect(board.neighbours(3).length, 3);
      expect(board.neighbours(5).length, 8);
    });

    test('neighbours never wrap around an edge', () {
      // Cell 4 starts row 1; cell 3 ends row 0. They are adjacent in the flat
      // list but not on the board.
      expect(board.neighbours(4), isNot(contains(3)));
    });
  });

  group('solver', () {
    test('counts adjacent mines', () {
      final mines = List<bool>.filled(9, false);
      mines[0] = true;
      mines[2] = true;
      final board = Board(width: 3, height: 3, mines: mines);
      expect(board.adjacentMines(1), 2);
      expect(board.adjacentMines(8), 0);
    });

    test('opening a zero region floods outward', () {
      final mines = List<bool>.filled(25, false);
      mines[24] = true;
      final board = Board(width: 5, height: 5, mines: mines);
      final known = List<Known>.filled(25, Known.hidden);
      MinesweeperSolver.reveal(board, 0, known);
      expect(known[0], Known.revealed);
      expect(known[12], Known.revealed);
      expect(known[24], Known.hidden, reason: 'the mine is never revealed');
    });

    test('solves a board that needs only counting', () {
      final mines = List<bool>.filled(25, false);
      mines[24] = true;
      final board = Board(width: 5, height: 5, mines: mines);
      expect(MinesweeperSolver.solve(board, 0).solved, isTrue);
    });

    test('refuses a board that needs a guess', () {
      // One mine somewhere in a strip, with nothing to distinguish the ends.
      final board = Board(
        width: 5,
        height: 1,
        mines: const [false, false, true, false, false],
      );
      expect(MinesweeperSolver.solve(board, 0).solved, isFalse);
    });

    test('never proposes a mine as a safe cell', () {
      final mines = List<bool>.filled(25, false);
      mines[24] = true;
      final board = Board(width: 5, height: 5, mines: mines);
      final known = List<Known>.filled(25, Known.hidden);
      MinesweeperSolver.reveal(board, 0, known);
      final safe = MinesweeperSolver.safeCell(board, known);
      if (safe != null) expect(board.mines[safe], isFalse);
    });
  });

  group('generator', () {
    test('is deterministic', () async {
      final a = await gen.generate('beginner', 2468) as MinesweeperPuzzle;
      final b = await gen.generate('beginner', 2468) as MinesweeperPuzzle;
      expect(a.mines, b.mines);
      expect(a.opening, b.opening);
    });

    test('places exactly the tier mine count', () async {
      const expected = {'beginner': 10, 'intermediate': 40, 'expert': 99};
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 1357) as MinesweeperPuzzle;
        expect(p.mineCount, expected[tier.id]);
      }
    });

    test('board dimensions match the tier', () async {
      const expected = {
        'beginner': [9, 9],
        'intermediate': [16, 16],
        'expert': [30, 16],
      };
      for (final tier in gen.tiers) {
        final p = await gen.generate(tier.id, 99) as MinesweeperPuzzle;
        expect([p.width, p.height], expected[tier.id]);
      }
    });
  });

  group('shipped manifest', () {
    late SeedManifest manifest;

    setUpAll(() {
      manifest = SeedManifest.fromJson(
        jsonDecode(
          File('assets/manifests/minesweeper.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      );
    });

    test('covers every declared level', () {
      expect(manifest.generatorVersion, MinesweeperGenerator.version);
      for (final tier in gen.tiers) {
        expect(manifest.levelCountFor(tier.id), tier.levelCount);
      }
    });

    test('every shipped board is no-guess and opens on a zero region',
        () async {
      for (final tier in gen.tiers) {
        final band = gen.difficultyBandFor(tier.id);
        for (var level = 0; level < tier.levelCount; level++) {
          final seed = manifest.seedFor(tier.id, level);
          final p = await gen.generate(tier.id, seed) as MinesweeperPuzzle;
          final where = '${tier.id} level ${level + 1} (seed $seed)';

          expect(p.mines[p.opening], isFalse, reason: '$where opens on a mine');
          expect(p.board.adjacentMines(p.opening), 0,
              reason: '$where does not open a zero region');

          expect(MinesweeperSolver.solve(p.board, p.opening).solved, isTrue,
              reason: '$where needs guessing');

          final v = await gen.validate(p);
          expect(v.uniqueSolution, isTrue, reason: where);
          expect(v.difficultyScore, inInclusiveRange(band.$1, band.$2),
              reason: '$where is filed in the wrong tier');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 6)));
  });

  group('module', () {
    final module = MinesweeperModule();

    Future<GameSession> session(String tier, int seed) async =>
        module.createSession(
          puzzle: await module.generate(tier, seed),
          tier: tier,
          levelIndex: 0,
          seed: seed,
          sessionId: 's1',
        );

    test('a fresh board is fully closed, and beginAt opens the region',
        () async {
      final s = await session('beginner', 111);
      final state = s.boardState as MinesweeperState;
      expect(state.started, isFalse);
      expect(state.known.every((k) => k != Known.revealed), isTrue,
          reason: 'Minesweeper starts closed; the opening is spent on the '
              'first tap instead');

      // Whatever the player aims at, the guaranteed opening is what gets
      // spent — that is what the no-guess proof was built on.
      final mine = state.mines.indexOf(true);
      state.beginAt(mine);
      expect(state.known[state.opening], Known.revealed);
      expect(
        state.known.where((k) => k == Known.revealed).length,
        greaterThan(1),
      );
      expect(state.detonated, isEmpty);
      expect(state.lost, isFalse);
      expect(state.isSolved, isFalse);
    });

    test('round-trips board state including flags', () async {
      final s = await session('beginner', 222);
      final state = s.boardState as MinesweeperState;
      state.flags.add(state.known.indexOf(Known.hidden));
      state.detonated.add(state.mines.indexOf(true));
      state.flagMode = true;

      final restored =
          module.deserialize(s.identityJson(module.serialize(s)));
      final r = restored.boardState as MinesweeperState;
      expect(r.width, state.width);
      expect(r.mines, state.mines);
      expect(r.known, state.known);
      expect(r.flags, state.flags);
      expect(r.detonated, state.detonated);
      expect(r.flagMode, isTrue);
    });

    test('is solved when every safe cell is open, flags aside', () async {
      final s = await session('beginner', 333);
      final state = s.boardState as MinesweeperState;
      for (var i = 0; i < state.mines.length; i++) {
        if (!state.mines[i]) state.known[i] = Known.revealed;
      }
      expect(state.isSolved, isTrue, reason: 'mines need no flags');
    });

    test('a hint only ever opens a safe cell', () async {
      final s = await session('beginner', 444);
      final state = s.boardState as MinesweeperState;
      expect(module.applyHint(s), isNotNull);
      final openedMines = [
        for (var i = 0; i < state.mines.length; i++)
          if (state.known[i] == Known.revealed && state.mines[i]) i,
      ];
      expect(openedMines, isEmpty, reason: 'a hint must never open a mine');
    });

    test('a solved board offers no hint', () async {
      final s = await session('beginner', 555);
      final state = s.boardState as MinesweeperState;
      for (var i = 0; i < state.mines.length; i++) {
        if (!state.mines[i]) state.known[i] = Known.revealed;
      }
      expect(module.applyHint(s), isNull);
    });
  });
}
