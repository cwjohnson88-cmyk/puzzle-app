
import 'package:flutter/material.dart' hide Tab;

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/jigsaw/jigsaw_module.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';

JigsawState build({
  int rows = 4,
  int cols = 5,
  int seed = 4242,
  Size board = const Size(500, 400),
}) =>
    JigsawState.fresh(
      imagePath: 'x.jpg',
      thumbnailPath: 'x-thumb.jpg',
      imageWidth: board.width.toInt(),
      imageHeight: board.height.toInt(),
      cut: JigsawCut.fromSeed(seed, rows, cols),
      boardSize: board,
    );

void main() {
  group('grid choice', () {
    test('a square image gets a square grid', () {
      final grid = JigsawCut.gridFor(1.0, 100);
      expect(grid.rows, grid.cols);
      expect(grid.rows * grid.cols, 100);
    });

    test('a wide image gets more columns than rows', () {
      final grid = JigsawCut.gridFor(16 / 9, 144);
      expect(grid.cols, greaterThan(grid.rows));
    });

    test('a tall image gets more rows than columns', () {
      final grid = JigsawCut.gridFor(9 / 16, 144);
      expect(grid.rows, greaterThan(grid.cols));
    });

    test('the real count stays close to the label', () {
      for (final target in JigsawModule.largeCounts) {
        for (final aspect in [1.0, 3 / 2, 16 / 9, 2 / 3]) {
          final grid = JigsawCut.gridFor(aspect, target);
          final count = grid.rows * grid.cols;
          expect(count, greaterThan(target * 0.7), reason: '$target @ $aspect');
          expect(count, lessThan(target * 1.3), reason: '$target @ $aspect');
        }
      }
    });

    test('pieces come out near square', () {
      // §8: the grid is matched to the aspect ratio so pieces stay near-square.
      for (final aspect in [1.0, 3 / 2, 16 / 9, 4 / 5]) {
        final grid = JigsawCut.gridFor(aspect, 150);
        final pieceAspect = (aspect * grid.rows) / grid.cols;
        expect(pieceAspect, greaterThan(0.6), reason: 'aspect $aspect');
        expect(pieceAspect, lessThan(1.7), reason: 'aspect $aspect');
      }
    });
  });

  group('cut', () {
    test('is deterministic for a seed', () {
      final a = JigsawCut.fromSeed(99, 4, 5);
      final b = JigsawCut.fromSeed(99, 4, 5);
      expect(a.verticalTabs, b.verticalTabs);
      expect(a.horizontalTabs, b.horizontalTabs);
    });

    test('outer edges are flat', () {
      final cut = JigsawCut.fromSeed(7, 4, 5);
      for (var i = 0; i < cut.pieceCount; i++) {
        final e = cut.edgesFor(i);
        final r = i ~/ cut.cols, c = i % cut.cols;
        if (r == 0) expect(e.top, Tab.none);
        if (r == cut.rows - 1) expect(e.bottom, Tab.none);
        if (c == 0) expect(e.left, Tab.none);
        if (c == cut.cols - 1) expect(e.right, Tab.none);
      }
    });

    test('adjacent pieces interlock exactly', () {
      // The whole point of sharing edges: a tab on one side must be a matching
      // blank on the other, or pieces would not fit together.
      final cut = JigsawCut.fromSeed(31337, 5, 6);
      for (var r = 0; r < cut.rows; r++) {
        for (var c = 0; c < cut.cols; c++) {
          final i = r * cut.cols + c;
          if (c < cut.cols - 1) {
            final right = cut.edgesFor(i).right;
            final leftOfNext = cut.edgesFor(i + 1).left;
            expect(right, isNot(Tab.none));
            expect(
              leftOfNext,
              right == Tab.out ? Tab.into : Tab.out,
              reason: 'piece $i right vs ${i + 1} left',
            );
          }
          if (r < cut.rows - 1) {
            final bottom = cut.edgesFor(i).bottom;
            final topOfNext = cut.edgesFor(i + cut.cols).top;
            expect(bottom, isNot(Tab.none));
            expect(
              topOfNext,
              bottom == Tab.out ? Tab.into : Tab.out,
              reason: 'piece $i bottom vs ${i + cut.cols} top',
            );
          }
        }
      }
    });

    test('identifies edge pieces', () {
      final cut = JigsawCut.fromSeed(1, 4, 4);
      expect(cut.isEdgePiece(0), isTrue);
      expect(cut.isEdgePiece(3), isTrue);
      expect(cut.isEdgePiece(15), isTrue);
      expect(cut.isEdgePiece(5), isFalse, reason: 'interior');
      final edges = [
        for (var i = 0; i < 16; i++)
          if (cut.isEdgePiece(i)) i,
      ];
      expect(edges.length, 12, reason: '4x4 has 12 border pieces');
    });
  });

  group('piece shape', () {
    test('produces a closed path that covers the cell', () {
      final cut = JigsawCut.fromSeed(5, 3, 3);
      const cell = Size(100, 80);
      final tab = PieceShape.tabSizeFor(cell);
      for (var i = 0; i < cut.pieceCount; i++) {
        final path = PieceShape.pathFor(
          edges: cut.edgesFor(i),
          wander: cut.cornersFor(i),
          cell: cell,
          tab: tab,
        );
        final margin = PieceShape.marginFor(cell);
        final wander = PieceShape.wanderFor(cell);
        final bounds = path.getBounds();

        // Corners wander now, so a piece no longer spans its cell exactly —
        // but it must stay inside the surface it is drawn on, and it must
        // still cover the cell to within one wander.
        expect(bounds.left, greaterThanOrEqualTo(-0.01));
        expect(bounds.top, greaterThanOrEqualTo(-0.01));
        expect(bounds.right, lessThanOrEqualTo(cell.width + margin * 2 + 0.01));
        expect(
            bounds.bottom, lessThanOrEqualTo(cell.height + margin * 2 + 0.01));
        expect(bounds.left, lessThanOrEqualTo(margin + wander + 0.01));
        expect(bounds.top, lessThanOrEqualTo(margin + wander + 0.01));
        expect(bounds.right,
            greaterThanOrEqualTo(margin + cell.width - wander - 0.01));
        expect(bounds.bottom,
            greaterThanOrEqualTo(margin + cell.height - wander - 0.01));

        // And the centre of the cell is inside it.
        expect(
          path.contains(
              Offset(margin + cell.width / 2, margin + cell.height / 2)),
          isTrue,
        );
      }
    });

    test('tab depth scales with the smaller cell dimension', () {
      expect(PieceShape.tabSizeFor(const Size(100, 50)), closeTo(11, 0.01));
      expect(PieceShape.tabSizeFor(const Size(50, 100)), closeTo(11, 0.01));
    });
  });

  group('state', () {
    test('starts with every piece in the tray and none placed', () {
      final s = build();
      expect(s.tray.length, 20);
      expect(s.placedCount, 0);
      expect(s.isSolved, isFalse);
      expect(s.progress, 0);
    });

    test('home positions tile the board exactly', () {
      final s = build();
      expect(s.homeOf(0), Offset.zero);
      expect(s.homeOf(4), Offset(s.cellSize.width * 4, 0));
      expect(s.homeOf(5), Offset(0, s.cellSize.height));
      expect(
        s.homeOf(19),
        Offset(s.cellSize.width * 4, s.cellSize.height * 3),
      );
    });

    test('a piece dropped near home snaps and counts as placed', () {
      final s = build();
      final nudge = s.snapTolerance * 0.5;
      final placed = s.dropOnBoard(7, s.homeOf(7) + Offset(nudge, 0));
      expect(placed, isTrue);
      expect(s.pieces[7].placed, isTrue);
      expect(s.pieces[7].position, s.homeOf(7));
      expect(s.tray, isNot(contains(7)));
    });

    test('a piece dropped far from home does not snap', () {
      final s = build();
      final far = s.homeOf(7) + Offset(s.snapTolerance * 3, 0);
      expect(s.dropOnBoard(7, far), isFalse);
      expect(s.pieces[7].placed, isFalse);
    });

    test('joined pieces move as one group', () {
      final s = build();
      s.dropOnBoard(0, s.homeOf(0));
      s.dropOnBoard(1, s.homeOf(1));
      expect(s.pieces[0].group, s.pieces[1].group,
          reason: 'neighbours merge when both are placed');
      expect(s.groupOf(0).length, 2);
    });

    test('a group only merges with pieces that are actually adjacent', () {
      final s = build();
      s.dropOnBoard(0, s.homeOf(0));
      s.dropOnBoard(2, s.homeOf(2)); // same row, one gap away
      expect(s.pieces[0].group, isNot(s.pieces[2].group));
    });

    test('neighbouring pieces are cut along exactly the same line', () {
      // The whole point of varying the cut is that it must not stop the pieces
      // interlocking. Two pieces sharing an edge have to be cut along one line,
      // to the pixel — sample both and compare.
      final s = build(rows: 5, cols: 6);
      final cell = s.cellSize;

      List<Offset> sample(int index, PieceSide side) {
        final margin = PieceShape.marginFor(cell);
        final path = s
            .sidePath(index, side)
            .shift(s.homeOf(index) - Offset(margin, margin));
        final metric = path.computeMetrics().first;
        return [
          for (var t = 0; t <= 40; t++)
            metric.getTangentForOffset(metric.length * t / 40)!.position,
        ];
      }

      var checked = 0;
      for (var i = 0; i < s.cut.pieceCount; i++) {
        final r = i ~/ s.cut.cols;
        final c = i % s.cut.cols;
        if (c < s.cut.cols - 1) {
          final mine = sample(i, PieceSide.right);
          final theirs = sample(i + 1, PieceSide.left).reversed.toList();
          for (var k = 0; k < mine.length; k++) {
            expect((mine[k] - theirs[k]).distance, lessThan(0.01),
                reason: 'vertical seam between $i and ${i + 1}');
          }
          checked++;
        }
        if (r < s.cut.rows - 1) {
          final mine = sample(i, PieceSide.bottom);
          final theirs =
              sample(i + s.cut.cols, PieceSide.top).reversed.toList();
          for (var k = 0; k < mine.length; k++) {
            expect((mine[k] - theirs[k]).distance, lessThan(0.01),
                reason: 'horizontal seam between $i and ${i + s.cut.cols}');
          }
          checked++;
        }
      }
      expect(checked, 49);
    });

    test('the pieces tile the picture: no overlaps, no holes', () {
      // The real guarantee. Corners are rounded and the lattice wanders, so
      // the arithmetic that used to make this obvious no longer does — sample
      // the board and count how many pieces claim each point.
      final s = build(rows: 4, cols: 5, board: const Size(500, 400));
      final cell = s.cellSize;
      final margin = PieceShape.marginFor(cell);
      final paths = [
        for (var i = 0; i < s.cut.pieceCount; i++)
          s.piecePath(i).shift(s.homeOf(i) - Offset(margin, margin)),
      ];

      // A point sitting exactly on a shared cut reads as inside both pieces,
      // which is not an overlap. A real one survives being nudged.
      bool reallyInsideBoth(Offset at, List<Path> two) {
        for (final d in const [
          Offset(0.6, 0),
          Offset(-0.6, 0),
          Offset(0, 0.6),
          Offset(0, -0.6),
        ]) {
          if (!two.every((p) => p.contains(at + d))) return false;
        }
        return true;
      }

      var covered = 0;
      var uncovered = 0;
      for (var x = 2; x < 500; x += 7) {
        for (var y = 2; y < 400; y += 7) {
          final at = Offset(x.toDouble(), y.toDouble());
          final claims = [for (final p in paths) if (p.contains(at)) p];
          if (claims.length > 1) {
            expect(reallyInsideBoth(at, claims), isFalse,
                reason: 'two pieces genuinely overlap at $at');
          }
          if (claims.isEmpty) {
            uncovered++;
          } else {
            covered++;
          }
        }
      }
      // Only the pinprick where four pieces meet may go uncovered.
      expect(uncovered / (covered + uncovered), lessThan(0.005),
          reason: '$uncovered of ${covered + uncovered} points fell in a gap');
    });

    test('the frame stays a true rectangle', () {
      final cut = JigsawCut.fromSeed(1234, 6, 7);
      for (var r = 0; r <= cut.rows; r++) {
        for (var c = 0; c <= cut.cols; c++) {
          final j = cut.vertexJitter[r * (cut.cols + 1) + c];
          if (r == 0 || r == cut.rows) {
            expect(j.dy, 0,
                reason: 'a vertex on the top or bottom edge may slide along '
                    'it but never off it');
          }
          if (c == 0 || c == cut.cols) expect(j.dx, 0);
          final corner = (r == 0 || r == cut.rows) && (c == 0 || c == cut.cols);
          if (corner) expect(j, Offset.zero);
        }
      }
    });

    test('the lattice actually wanders', () {
      final cut = JigsawCut.fromSeed(1234, 6, 7);
      final interior = [
        for (var r = 1; r < cut.rows; r++)
          for (var c = 1; c < cut.cols; c++)
            cut.vertexJitter[r * (cut.cols + 1) + c],
      ];
      expect(interior.where((o) => o.distance > 0.25).length,
          greaterThan(interior.length ~/ 2),
          reason: 'most interior vertices should be off the tidy grid');
      for (final o in interior) {
        expect(o.dx.abs(), lessThanOrEqualTo(1.0));
        expect(o.dy.abs(), lessThanOrEqualTo(1.0));
      }
    });

    test('the cut actually varies from edge to edge', () {
      final cut = JigsawCut.fromSeed(2468, 6, 6);
      final centres = {for (final e in cut.verticalShapes) e.centre};
      final spans = {for (final e in cut.verticalShapes) e.span};
      final depths = {for (final e in cut.verticalShapes) e.depth};
      expect(centres.length, greaterThan(20),
          reason: 'necks must not all sit in the same place');
      expect(spans.length, greaterThan(20));
      expect(depths.length, greaterThan(20));
      // ...but stay within sane bounds, or pieces stop looking like pieces.
      for (final e in cut.verticalShapes) {
        expect(e.centre, inInclusiveRange(0.40, 0.60));
        expect(e.span, inInclusiveRange(0.20, 0.37));
        expect(e.depth, inInclusiveRange(0.80, 1.25));
        expect(e.lean.abs(), lessThanOrEqualTo(0.06));
      }
    });

    test('the same cut is reproduced on reload, shapes included', () {
      final a = build();
      final b = JigsawState.fromJson(a.toJson());
      for (var i = 0; i < a.cut.verticalShapes.length; i++) {
        expect(b.cut.verticalShapes[i].centre, a.cut.verticalShapes[i].centre);
        expect(b.cut.verticalShapes[i].span, a.cut.verticalShapes[i].span);
        expect(b.cut.verticalShapes[i].depth, a.cut.verticalShapes[i].depth);
        expect(b.cut.verticalShapes[i].lean, a.cut.verticalShapes[i].lean);
      }
    });

    test('the frame sides of a piece have nothing beyond them', () {
      final s = build(); // 4 rows x 5 cols
      expect(s.neighbourOf(0, PieceSide.top), isNull);
      expect(s.neighbourOf(0, PieceSide.left), isNull);
      expect(s.neighbourOf(0, PieceSide.right), 1);
      expect(s.neighbourOf(0, PieceSide.bottom), 5);

      const last = 19; // bottom-right
      expect(s.neighbourOf(last, PieceSide.right), isNull);
      expect(s.neighbourOf(last, PieceSide.bottom), isNull);
      expect(s.neighbourOf(last, PieceSide.left), 18);
      expect(s.neighbourOf(last, PieceSide.top), 14);
    });

    test('a side counts as joined only once the neighbour is placed', () {
      final s = build();
      s.dropOnBoard(5, s.homeOf(5));
      expect(s.pieces[5].placed, isTrue);
      for (final side in PieceSide.values) {
        expect(s.isJoined(5, side), isFalse,
            reason: 'it is alone on the board, so every side is exposed');
      }

      s.dropOnBoard(6, s.homeOf(6)); // the piece to its right
      expect(s.isJoined(5, PieceSide.right), isTrue);
      expect(s.isJoined(6, PieceSide.left), isTrue);
      expect(s.isJoined(5, PieceSide.top), isFalse);
      expect(s.isJoined(6, PieceSide.right), isFalse);
    });

    test('a loose neighbour sitting on top of its home does not join', () {
      final s = build();
      s.dropOnBoard(5, s.homeOf(5));
      // Dropped a long way from home: it is on the board but not placed.
      s.dropOnBoard(6, const Offset(500, 400));
      expect(s.pieces[6].placed, isFalse);
      expect(s.isJoined(5, PieceSide.right), isFalse);
    });

    test('side outlines are cached, and cover the whole piece', () {
      final s = build();
      final first = s.sidePath(3, PieceSide.top);
      expect(identical(s.sidePath(3, PieceSide.top), first), isTrue);
      for (final side in PieceSide.values) {
        expect(s.sidePath(3, side).computeMetrics().isNotEmpty, isTrue);
      }
    });

    test('a near miss still locks home, at the border as well as the field',
        () {
      // Small pieces: the fraction-of-a-piece rule alone gives a target no
      // fingertip can hit, which is why a floor exists.
      final s = build(rows: 20, cols: 25, board: const Size(1000, 800));
      final cell = s.cellSize; // 40 x 40
      final fractionOnly = s.snapTolerance; // 0.25 * 40 = 10

      // A miss just outside the fraction-based target, with no floor.
      s.dropOnBoard(200, s.homeOf(200) + Offset(fractionOnly + 4, 0));
      expect(s.pieces[200].placed, isFalse);

      // The same miss, with the floor the board supplies.
      s.dropOnBoard(201, s.homeOf(201) + Offset(fractionOnly + 4, 0),
          minimumSnap: 26);
      expect(s.pieces[201].placed, isTrue);
      expect(s.pieces[201].position, s.homeOf(201));

      // A corner piece, dragged past the edge: the clamp puts it on the border
      // and it must lock there just the same.
      s.dropOnBoard(0, const Offset(-50, -50), minimumSnap: 26);
      expect(s.pieces[0].placed, isTrue,
          reason: 'the border is where a border piece belongs');

      // The far corner, likewise.
      final farCorner = s.cut.pieceCount - 1;
      s.dropOnBoard(farCorner, const Offset(9999, 9999), minimumSnap: 26);
      expect(s.pieces[farCorner].placed, isTrue);
      expect(s.pieces[farCorner].position,
          Offset(1000 - cell.width, 800 - cell.height));
    });

    test('the snap setting actually moves the target', () {
      final s = build();
      final loose = s.snapTolerance;
      s.snapFraction = 0.7;
      expect(s.snapTolerance, greaterThan(loose));

      final miss = s.homeOf(6) + Offset(loose + 2, 0);
      s.dropOnBoard(6, miss);
      expect(s.pieces[6].placed, isTrue,
          reason: 'a wider setting has to forgive a wider miss');
    });

    test('a piece cannot be slid off the mat', () {
      final s = build(); // 500x400 board
      final cell = s.cellSize;

      s.dropOnBoard(7, const Offset(-400, -300));
      expect(s.pieces[7].position, Offset.zero,
          reason: 'off the top-left corner is pulled back onto the picture');

      s.dropOnBoard(8, const Offset(9999, 9999));
      expect(
        s.pieces[8].position,
        Offset(500 - cell.width, 400 - cell.height),
        reason: 'and off the bottom-right, the same',
      );

      for (final piece in s.pieces.where((p) => !s.tray.contains(p.index))) {
        expect(piece.position.dx, greaterThanOrEqualTo(0));
        expect(piece.position.dy, greaterThanOrEqualTo(0));
        expect(piece.position.dx + cell.width, lessThanOrEqualTo(500.001));
        expect(piece.position.dy + cell.height, lessThanOrEqualTo(400.001));
      }
    });

    test('clamping never pulls a joined group apart', () {
      final s = build();
      // Join two neighbours by placing both.
      s.dropOnBoard(0, s.homeOf(0));
      s.dropOnBoard(1, s.homeOf(1));
      expect(s.pieces[0].group, s.pieces[1].group);

      final before = s.pieces[1].position - s.pieces[0].position;
      s.dropOnBoard(0, const Offset(-999, -999));
      expect(s.pieces[1].position - s.pieces[0].position, before,
          reason: 'they move as one, clamp or no clamp');
      expect(s.pieces[1].position.dx + s.cellSize.width,
          lessThanOrEqualTo(500.001));
    });

    test('reopening a puzzle rescues a piece stranded off the mat', () {
      final s = build();
      s.dropOnBoard(4, const Offset(100, 100));
      // Forge a save from before the clamp existed.
      final json = s.toJson();
      final pieces = (json['pieces'] as List).cast<String>();
      pieces[4] = '-800,-600,4,0';
      json['pieces'] = pieces;

      final restored = JigsawState.fromJson(json);
      expect(restored.pieces[4].placed, isFalse);
      expect(restored.pieces[4].position, Offset.zero,
          reason: 'it comes back onto the picture where it can be reached');
    });

    test('a loose piece can go back in the drawer, in piece order', () {
      final s = build();
      s.dropOnBoard(7, const Offset(300, 200));
      expect(s.tray, isNot(contains(7)));
      expect(s.pieces[7].placed, isFalse);

      s.returnToTray(7);
      expect(s.tray, contains(7));
      // Back where it belongs in the order, not appended to the end.
      final at = s.tray.indexOf(7);
      if (at > 0) expect(s.tray[at - 1], lessThan(7));
      if (at < s.tray.length - 1) expect(s.tray[at + 1], greaterThan(7));
    });

    test('a placed piece cannot be sent back to the drawer', () {
      final s = build();
      s.dropOnBoard(7, s.homeOf(7));
      expect(s.pieces[7].placed, isTrue);
      s.returnToTray(7);
      expect(s.tray, isNot(contains(7)),
          reason: 'it is part of the picture now');
    });

    test('returning a piece twice does not duplicate it', () {
      final s = build();
      s.dropOnBoard(3, const Offset(250, 150));
      s.returnToTray(3);
      s.returnToTray(3);
      expect(s.tray.where((i) => i == 3).length, 1);
    });

    test('is solved once every piece is placed', () {
      final s = build(rows: 2, cols: 2);
      for (var i = 0; i < 4; i++) {
        s.dropOnBoard(i, s.homeOf(i));
      }
      expect(s.isSolved, isTrue);
      expect(s.progress, 1.0);
      expect(s.tray, isEmpty);
    });

    test('the edges filter hides interior pieces without reordering', () {
      final s = build();
      final before = [...s.tray];
      s.edgesOnly = true;
      final visible = s.trayVisible;
      expect(visible.every(s.cut.isEdgePiece), isTrue);
      expect(visible.length, lessThan(before.length));
      // §8: filtering must not shuffle the underlying tray.
      expect(s.tray, before);
    });

    test('snap tolerance is a fraction of piece size', () {
      final s = build();
      final smaller =
          s.cellSize.width < s.cellSize.height ? s.cellSize.width : s.cellSize.height;
      expect(s.snapTolerance, closeTo(smaller * 0.25, 0.001));
    });

    test('round-trips through json with positions and groups intact', () {
      final s = build();
      s.dropOnBoard(0, s.homeOf(0));
      s.dropOnBoard(1, s.homeOf(1));
      s.dropOnBoard(9, const Offset(321.5, 87.25));
      s.edgesOnly = true;
      s.preview = PreviewMode.guide;

      final restored = JigsawState.fromJson(s.toJson());
      expect(restored.cut.rows, s.cut.rows);
      expect(restored.cut.cols, s.cut.cols);
      expect(restored.cut.verticalTabs, s.cut.verticalTabs);
      expect(restored.cut.horizontalTabs, s.cut.horizontalTabs);
      expect(restored.boardSize, s.boardSize);
      expect(restored.tray, s.tray);
      expect(restored.edgesOnly, isTrue);
      expect(restored.preview, PreviewMode.guide);
      expect(restored.placedCount, s.placedCount);
      for (var i = 0; i < s.pieces.length; i++) {
        expect(restored.pieces[i].placed, s.pieces[i].placed, reason: 'piece $i');
        expect(restored.pieces[i].group, s.pieces[i].group, reason: 'piece $i');
        expect(
          (restored.pieces[i].position - s.pieces[i].position).distance,
          lessThan(0.1),
          reason: 'piece $i position',
        );
      }
    });
  });

  group('module', () {
    final module = JigsawModule();

    test('preview cycles off -> full -> guide -> off', () {
      expect(PreviewMode.off.next, PreviewMode.full);
      expect(PreviewMode.full.next, PreviewMode.guide);
      expect(PreviewMode.guide.next, PreviewMode.off);
    });

    test('only the full picture suspends placing', () {
      expect(PreviewMode.off.allowsPlacing, isTrue);
      expect(PreviewMode.guide.allowsPlacing, isTrue,
          reason: 'the faded guide is meant to be built on top of');
      expect(PreviewMode.full.allowsPlacing, isFalse);
    });

    test('a session saved before the cycle reopens as the faded guide', () {
      final s = build();
      final legacy = s.toJson()..remove('preview');
      legacy['showPreview'] = true;
      expect(JigsawState.fromJson(legacy).preview, PreviewMode.guide);

      final legacyOff = s.toJson()..remove('preview');
      legacyOff['showPreview'] = false;
      expect(JigsawState.fromJson(legacyOff).preview, PreviewMode.off);
    });

    test('declines the running clock but still records the time', () {
      expect(module.showsTimer, isFalse,
          reason: 'a jigsaw is something you sink into, not a race');
      // Every other game keeps it.
      expect(_AlwaysTimed().showsTimer, isTrue);
    });

    test('is a free-play module with concurrent sessions', () {
      expect(module.supportsConcurrentSessions, isTrue);
      expect(module, isA<FreePlayModule>());
      expect(module, isNot(isA<LadderModule>()));
    });

    test('a hint places exactly one piece, correctly', () {
      final s = build(rows: 2, cols: 2);
      final session = GameSession(
        sessionId: 'j1',
        gameId: 'jigsaw',
        generatorVersion: JigsawModule.version,
        boardState: s,
      );
      expect(module.applyHint(session), isNotNull);
      expect(s.placedCount, 1);
      final placed = s.pieces.firstWhere((p) => p.placed);
      expect(placed.position, s.homeOf(placed.index));
    });

    test('a finished puzzle offers no hint', () {
      final s = build(rows: 2, cols: 2);
      for (var i = 0; i < 4; i++) {
        s.dropOnBoard(i, s.homeOf(i));
      }
      final session = GameSession(
        sessionId: 'j2',
        gameId: 'jigsaw',
        generatorVersion: JigsawModule.version,
        boardState: s,
      );
      expect(module.applyHint(session), isNull);
    });

    test('serializes through the module contract', () {
      final s = build(rows: 3, cols: 3);
      s.dropOnBoard(4, s.homeOf(4));
      final session = GameSession(
        sessionId: 'j3',
        gameId: 'jigsaw',
        generatorVersion: JigsawModule.version,
        boardState: s,
        label: '9 pieces',
      );
      final restored =
          module.deserialize(session.identityJson(module.serialize(session)));
      final r = restored.boardState as JigsawState;
      expect(r.placedCount, 1);
      expect(r.imagePath, s.imagePath);
      expect(restored.label, '9 pieces');
    });
  });
}

/// Stands in for a module that has not overridden the default.
class _AlwaysTimed extends GameModule {
  @override
  String get id => 'x';
  @override
  String get displayName => 'X';
  @override
  IconData get icon => Icons.abc;
  @override
  int get generatorVersion => 1;
  @override
  Widget buildBoard(BuildContext context, GameSession session) =>
      const SizedBox.shrink();
  @override
  Map<String, dynamic> serialize(GameSession session) => const {};
  @override
  GameSession deserialize(Map<String, dynamic> json) =>
      GameSession.fromIdentityJson(json, const {});
  @override
  HintResult? applyHint(GameSession session) => null;
}
