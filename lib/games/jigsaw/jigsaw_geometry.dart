import 'dart:math' as math;
import 'dart:ui';

import '../../shell/util/prng.dart';

/// Which way a tab points across an edge.
enum Tab { none, out, into }

/// One side of a piece. Needed because a placed piece is not lit as a whole:
/// each side is treated according to what is (or is not) next to it.
enum PieceSide { top, right, bottom, left }

/// How one interlocking edge is cut.
///
/// A puzzle whose every tab is the same size, in the same place, with the same
/// roundness reads as machine-stamped and, worse, gives the player nothing to
/// recognise a piece by. Real cuts wander: the neck sits off-centre, heads are
/// fat or narrow, some lean. All four numbers are shared with the neighbour
/// (inverted), which is what keeps the interlock exact rather than approximate.
class EdgeShape {
  /// Where along the edge the tab sits. 0.5 is the middle.
  final double centre;

  /// Width of the neck-to-neck span, as a fraction of the edge.
  final double span;

  /// Multiplier on the tab depth.
  final double depth;

  /// Sideways lean of the head, as a fraction of the edge.
  final double lean;

  const EdgeShape({
    required this.centre,
    required this.span,
    required this.depth,
    required this.lean,
  });

  /// The tab this app shipped with: dead centre, one size, no lean.
  static const classic =
      EdgeShape(centre: 0.5, span: 0.28, depth: 1.0, lean: 0.0);
}

/// The four edges of a piece, as tabs. Interior edges are generated once and
/// shared inverted with the neighbour, which is what makes pieces interlock
/// exactly rather than approximately (§8).
class PieceEdges {
  final Tab top;
  final Tab right;
  final Tab bottom;
  final Tab left;

  final EdgeShape topShape;
  final EdgeShape rightShape;
  final EdgeShape bottomShape;
  final EdgeShape leftShape;

  const PieceEdges({
    required this.top,
    required this.right,
    required this.bottom,
    required this.left,
    this.topShape = EdgeShape.classic,
    this.rightShape = EdgeShape.classic,
    this.bottomShape = EdgeShape.classic,
    this.leftShape = EdgeShape.classic,
  });

  ({Tab tab, EdgeShape shape}) side(PieceSide side) => switch (side) {
        PieceSide.top => (tab: top, shape: topShape),
        PieceSide.right => (tab: right, shape: rightShape),
        PieceSide.bottom => (tab: bottom, shape: bottomShape),
        PieceSide.left => (tab: left, shape: leftShape),
      };
}

/// How a puzzle is cut up: the grid, and the tab pattern on every interior
/// edge. Derived entirely from the session seed, so reopening a saved puzzle
/// reproduces the identical cut.
class JigsawCut {
  final int rows;
  final int cols;

  /// Vertical interior edges: [rows] x [cols - 1]. True means the tab points
  /// right, out of the left-hand piece.
  final List<bool> verticalTabs;

  /// Horizontal interior edges: [rows - 1] x [cols]. True means the tab points
  /// down, out of the upper piece.
  final List<bool> horizontalTabs;

  JigsawCut({
    required this.rows,
    required this.cols,
    required this.verticalTabs,
    required this.horizontalTabs,
  });

  /// One [EdgeShape] per interior edge, in the same order as the tab lists.
  ///
  /// Derived from the tab pattern itself rather than stored. That keeps the
  /// saved format unchanged — puzzles cut before shapes existed get the varied
  /// cut the moment they are reopened — and it is deterministic, so the same
  /// puzzle is cut the same way every time it loads. Shape is pure appearance:
  /// placement is grid arithmetic and does not consult it.
  late final List<EdgeShape> verticalShapes =
      _shapes('v', verticalTabs.length);
  late final List<EdgeShape> horizontalShapes =
      _shapes('h', horizontalTabs.length);

  List<EdgeShape> _shapes(String salt, int count) {
    final prng = Prng.stream(_shapeSeed, 1, 'shape-$salt');
    return [
      for (var i = 0; i < count; i++)
        EdgeShape(
          // Off-centre necks are what make one piece distinguishable from the
          // next at a glance.
          centre: 0.5 + (prng.nextDouble() - 0.5) * 0.16,
          span: 0.21 + prng.nextDouble() * 0.15,
          depth: 0.82 + prng.nextDouble() * 0.42,
          lean: (prng.nextDouble() - 0.5) * 0.10,
        ),
    ];
  }

  /// Where each lattice vertex actually sits, as an offset from the tidy grid
  /// position. Pieces take their corners from here, so four pieces meeting at
  /// a vertex all agree on where it is and the tiling stays exact.
  ///
  /// Vertices on the frame slide ALONG it but never off it, and the picture's
  /// four corners do not move at all — the puzzle still has to be the shape of
  /// the photograph.
  late final List<Offset> vertexJitter = _jitter();

  List<Offset> _jitter() {
    final prng = Prng.stream(_shapeSeed, 1, 'lattice');
    final out = <Offset>[];
    for (var r = 0; r <= rows; r++) {
      for (var c = 0; c <= cols; c++) {
        final free = (prng.nextDouble() - 0.5) * 2;
        final free2 = (prng.nextDouble() - 0.5) * 2;
        out.add(Offset(
          (c == 0 || c == cols) ? 0 : free,
          (r == 0 || r == rows) ? 0 : free2,
        ));
      }
    }
    return out;
  }

  /// The four corner displacements of a piece, clockwise from the top left, in
  /// units of [PieceShape.wanderFor].
  List<Offset> cornersFor(int index) {
    final r = index ~/ cols;
    final c = index % cols;
    Offset at(int vr, int vc) => vertexJitter[vr * (cols + 1) + vc];
    return [at(r, c), at(r, c + 1), at(r + 1, c + 1), at(r + 1, c)];
  }

  /// A stable 32-bit digest of the cut. Shifts and xors only — a 32x32 multiply
  /// would lose precision on the web and cut the same puzzle differently there.
  int get _shapeSeed {
    var h = rows * 31 + cols;
    for (final list in [verticalTabs, horizontalTabs]) {
      for (final bit in list) {
        h = ((h << 5) ^ (h >>> 2) ^ (bit ? 1 : 0)) & 0x7FFFFFFF;
      }
    }
    return h;
  }

  int get pieceCount => rows * cols;

  factory JigsawCut.fromSeed(int seed, int rows, int cols) {
    final prng = Prng.stream(seed, 1, 'cut');
    return JigsawCut(
      rows: rows,
      cols: cols,
      verticalTabs: [
        for (var i = 0; i < rows * (cols - 1); i++) prng.nextBool(),
      ],
      horizontalTabs: [
        for (var i = 0; i < (rows - 1) * cols; i++) prng.nextBool(),
      ],
    );
  }

  PieceEdges edgesFor(int index) {
    final r = index ~/ cols;
    final c = index % cols;

    // Each interior edge is read from the same slot by both pieces that share
    // it, tab and shape alike, which is what makes them interlock exactly.
    final leftAt = c == 0 ? -1 : r * (cols - 1) + (c - 1);
    final rightAt = c == cols - 1 ? -1 : r * (cols - 1) + c;
    final topAt = r == 0 ? -1 : (r - 1) * cols + c;
    final bottomAt = r == rows - 1 ? -1 : r * cols + c;

    return PieceEdges(
      left: leftAt < 0
          ? Tab.none
          : (verticalTabs[leftAt] ? Tab.into : Tab.out),
      right: rightAt < 0
          ? Tab.none
          : (verticalTabs[rightAt] ? Tab.out : Tab.into),
      top: topAt < 0 ? Tab.none : (horizontalTabs[topAt] ? Tab.into : Tab.out),
      bottom: bottomAt < 0
          ? Tab.none
          : (horizontalTabs[bottomAt] ? Tab.out : Tab.into),
      leftShape:
          leftAt < 0 ? EdgeShape.classic : verticalShapes[leftAt],
      rightShape:
          rightAt < 0 ? EdgeShape.classic : verticalShapes[rightAt],
      topShape: topAt < 0 ? EdgeShape.classic : horizontalShapes[topAt],
      bottomShape:
          bottomAt < 0 ? EdgeShape.classic : horizontalShapes[bottomAt],
    );
  }

  bool isEdgePiece(int index) {
    final r = index ~/ cols;
    final c = index % cols;
    return r == 0 || c == 0 || r == rows - 1 || c == cols - 1;
  }

  /// Chooses a grid whose cells are as close to square as possible for an image
  /// of this aspect ratio, near the requested piece count (§8: the label is
  /// approximate and the true count is shown on the setup screen).
  static ({int rows, int cols}) gridFor(double aspect, int target) {
    var best = (rows: 1, cols: target);
    var bestScore = double.infinity;

    for (var rows = 1; rows <= target; rows++) {
      final cols = (target / rows).round();
      if (cols < 1) continue;
      final count = rows * cols;
      if (count < target * 0.72 || count > target * 1.28) continue;

      // Piece aspect if the image is divided this way; 1.0 is square.
      final pieceAspect = (aspect * rows) / cols;
      final squareness = (math.log(pieceAspect)).abs();
      final countPenalty = (count - target).abs() / target;
      final score = squareness + countPenalty * 0.6;

      if (score < bestScore) {
        bestScore = score;
        best = (rows: rows, cols: cols);
      }
    }
    return best;
  }
}

/// Builds the outline of one piece as a closed path in piece-local coordinates,
/// where (0,0) is the top-left of the piece's grid cell.
///
/// Tabs extend beyond the cell, so the path is drawn into a canvas inset by
/// [tabSize] on every side; [pathFor] accounts for that offset itself.
abstract final class PieceShape {
  /// Tab depth as a fraction of the smaller cell dimension.
  static const double tabFraction = 0.22;

  /// How far a lattice vertex may wander from its tidy grid position, as a
  /// fraction of the smaller cell dimension. This is what stops the puzzle
  /// looking like graph paper: rows and columns bend, so no two pieces are
  /// even the same rectangle underneath.
  static const double wanderFraction = 0.13;

  /// How much of each corner is taken off, as a fraction of the tab depth.
  ///
  /// Four pieces meet at every vertex and their corner angles must add up to a
  /// full turn, so an exact tiling cannot have four rounded corners: something
  /// has to give. A real die-cut puzzle gives at exactly this point — the blade
  /// has a radius, and there is a pinprick where four pieces meet. Kept small
  /// enough to read as a softened corner rather than a hole.
  static const double corner = 0.16;

  static double tabSizeFor(Size cell) =>
      math.min(cell.width, cell.height) * tabFraction;

  static double wanderFor(Size cell) =>
      math.min(cell.width, cell.height) * wanderFraction;

  static double cornerFor(Size cell) => tabSizeFor(cell) * corner;

  /// How far the drawing surface is inset on every side: enough for an outward
  /// tab on a corner that has wandered as far as it may.
  static double marginFor(Size cell) => tabSizeFor(cell) + wanderFor(cell);

  /// The piece's four corners in local coordinates, clockwise from top left.
  static List<Offset> _corners(
    Size cell,
    double margin,
    List<Offset> wander,
    double amount,
  ) {
    final w = cell.width;
    final h = cell.height;
    final base = [
      Offset(margin, margin),
      Offset(margin + w, margin),
      Offset(margin + w, margin + h),
      Offset(margin, margin + h),
    ];
    return [
      for (var i = 0; i < 4; i++) base[i] + wander[i] * amount,
    ];
  }

  static Path pathFor({
    required PieceEdges edges,
    required Size cell,
    required double tab,
    required List<Offset> wander,
  }) {
    final margin = marginFor(cell);
    final corners = _corners(cell, margin, wander, wanderFor(cell));
    final radius = cornerFor(cell);
    final path = Path();

    final runs = [
      for (var i = 0; i < 4; i++)
        _trim(corners[i], corners[(i + 1) % 4], radius),
    ];

    path.moveTo(runs[0].$1.dx, runs[0].$1.dy);
    for (var i = 0; i < 4; i++) {
      final side = PieceSide.values[i];
      final spec = edges.side(side);
      _edge(path, runs[i].$1, runs[i].$2, spec.tab, tab, _flips[i], spec.shape);
      // Round the turn through the corner rather than stopping dead at it.
      final next = runs[(i + 1) % 4].$1;
      path.quadraticBezierTo(
        corners[(i + 1) % 4].dx,
        corners[(i + 1) % 4].dy,
        next.dx,
        next.dy,
      );
    }
    path.close();
    return path;
  }

  /// The outline of a single [side], as an open path in the same coordinate
  /// space as [pathFor].
  ///
  /// This is the shared cut and nothing else — it stops short of the corners by
  /// the corner radius, so the neighbour across this seam produces exactly the
  /// same curve traced the other way. The corner fillets belong to the piece,
  /// not to the seam, which is why they are added by [pathFor] instead.
  static Path sidePath({
    required PieceEdges edges,
    required Size cell,
    required double tab,
    required PieceSide side,
    required List<Offset> wander,
  }) {
    final margin = marginFor(cell);
    final corners = _corners(cell, margin, wander, wanderFor(cell));
    final i = side.index;
    final (from, to) =
        _trim(corners[i], corners[(i + 1) % 4], cornerFor(cell));
    final spec = edges.side(side);

    final path = Path()..moveTo(from.dx, from.dy);
    _edge(path, from, to, spec.tab, tab, _flips[i], spec.shape);
    return path;
  }

  /// Pulls both ends of a side in by [radius], leaving room for the fillet.
  static (Offset, Offset) _trim(Offset from, Offset to, double radius) {
    final d = to - from;
    final length = d.distance;
    if (length <= radius * 2.5) return (from, to);
    final u = d / length;
    return (from + u * radius, to - u * radius);
  }

  /// Which sides are traced from their far end, in [PieceSide] order.
  static const _flips = [false, false, true, true];

  /// Draws one side from [from] to [to], bulging by a tab if there is one.
  ///
  /// [flip] mirrors the bulge so that "out" always means away from the piece
  /// centre regardless of which direction the side is being traced.
  static void _edge(
    Path path,
    Offset from,
    Offset to,
    Tab tab,
    double size,
    bool flip,
    EdgeShape shape,
  ) {
    if (tab == Tab.none) {
      path.lineTo(to.dx, to.dy);
      return;
    }

    final dx = to.dx - from.dx;
    final dy = to.dy - from.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    final ux = dx / length;
    final uy = dy / length;
    // Outward normal for a clockwise trace in y-down coordinates.
    //
    // This used to be its own negative, corrected by [flip] — which meant top
    // and right edges pointed the wrong way while bottom and left pointed the
    // right way. A tab and the socket it belongs in then bulged the SAME way,
    // each into the other's territory, so no two pieces ever truly interlocked:
    // they overlapped. Assembled, the double-drawn picture hid it; a pair that
    // came out socket-to-socket left a hole through to the mat instead.
    // [flip] now does one job only, which is telling this side which end it is
    // being traced from.
    final nx = uy;
    final ny = -ux;
    final direction = tab == Tab.out ? 1.0 : -1.0;
    final depth = size * direction * shape.depth;

    Offset along(double t, double out) => Offset(
          from.dx + ux * length * t + nx * out,
          from.dy + uy * length * t + ny * out,
        );

    // A tab: flat, a narrow neck, a round head, back to flat. Where the neck
    // sits, how wide it is, how deep and how far the head leans all come from
    // the edge's own [EdgeShape], so no two edges are cut quite alike.
    //
    // Traced from the far side when [flip] is set, so the neck's offset from
    // centre has to flip with it — otherwise a piece and its neighbour would
    // put the same tab in two different places and stop interlocking.
    final centre = flip ? 1 - shape.centre : shape.centre;
    final lean = (flip ? -shape.lean : shape.lean);
    final span = shape.span;
    final neckStart = centre - span / 2;
    final neckEnd = centre + span / 2;
    // Control points, as fractions of the span either side of the neck.
    const shoulder = 0.07;
    const flare = 0.29;

    path.lineTo(along(neckStart, 0).dx, along(neckStart, 0).dy);
    path.cubicTo(
      along(neckStart - span * shoulder, depth * 0.32).dx,
      along(neckStart - span * shoulder, depth * 0.32).dy,
      along(neckStart - span * flare + lean * 0.5, depth * 0.92).dx,
      along(neckStart - span * flare + lean * 0.5, depth * 0.92).dy,
      along(centre + lean, depth).dx,
      along(centre + lean, depth).dy,
    );
    path.cubicTo(
      along(neckEnd + span * flare + lean * 0.5, depth * 0.92).dx,
      along(neckEnd + span * flare + lean * 0.5, depth * 0.92).dy,
      along(neckEnd + span * shoulder, depth * 0.32).dx,
      along(neckEnd + span * shoulder, depth * 0.32).dy,
      along(neckEnd, 0).dx,
      along(neckEnd, 0).dy,
    );
    path.lineTo(to.dx, to.dy);
  }
}
