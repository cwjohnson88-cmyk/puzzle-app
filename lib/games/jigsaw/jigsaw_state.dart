import 'dart:math' as math;
import 'dart:ui';

import 'jigsaw_geometry.dart';

/// What the preview underlay is doing.
///
/// Three states rather than a toggle, because the two useful ones want
/// different rules. [full] is for looking at the picture, so it paints at full
/// colour and placing is suspended — dropping pieces onto an opaque copy of the
/// finished puzzle would be nonsense. [guide] is a deliberate crutch: a faded
/// wash you CAN build on top of, for when a puzzle is too hard to hold in your
/// head. Off is the honest way to play, and it is where the cycle starts.
enum PreviewMode {
  off,
  full,
  guide;

  PreviewMode get next => switch (this) {
        PreviewMode.off => PreviewMode.full,
        PreviewMode.full => PreviewMode.guide,
        PreviewMode.guide => PreviewMode.off,
      };

  /// Pieces cannot be moved while the full picture is up.
  bool get allowsPlacing => this != PreviewMode.full;

  static PreviewMode parse(String? name) => PreviewMode.values.firstWhere(
        (m) => m.name == name,
        orElse: () => PreviewMode.off,
      );
}

/// One piece's live position. [group] links pieces that have been joined and
/// now move as a unit (§8).
class Piece {
  final int index;

  /// Top-left of the piece's cell, in board coordinates.
  Offset position;

  /// Pieces sharing a group id move together.
  int group;

  bool placed;

  Piece({
    required this.index,
    required this.position,
    required this.group,
    this.placed = false,
  });
}

class JigsawState {
  final String imagePath;
  final String? thumbnailPath;
  final int imageWidth;
  final int imageHeight;
  final JigsawCut cut;

  /// Board-space size of the assembled picture.
  final Size boardSize;

  final List<Piece> pieces;

  /// Pieces still in the tray, in tray order. §8: never reorder this without
  /// the player asking — losing track of a piece you were watching is the most
  /// complained-about thing in every competing app.
  final List<int> tray;

  /// Show only edge pieces in the tray.
  bool edgesOnly;

  /// What the preview underlay is doing.
  PreviewMode preview;

  JigsawState({
    required this.imagePath,
    required this.thumbnailPath,
    required this.imageWidth,
    required this.imageHeight,
    required this.cut,
    required this.boardSize,
    required this.pieces,
    required this.tray,
    this.edgesOnly = false,
    this.preview = PreviewMode.off,
  });

  factory JigsawState.fresh({
    required String imagePath,
    required String? thumbnailPath,
    required int imageWidth,
    required int imageHeight,
    required JigsawCut cut,
    required Size boardSize,
  }) {
    final pieces = [
      for (var i = 0; i < cut.pieceCount; i++)
        Piece(index: i, position: Offset.zero, group: i),
    ];
    return JigsawState(
      imagePath: imagePath,
      thumbnailPath: thumbnailPath,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      cut: cut,
      boardSize: boardSize,
      pieces: pieces,
      tray: [for (var i = 0; i < cut.pieceCount; i++) i],
    );
  }

  Size get cellSize =>
      Size(boardSize.width / cut.cols, boardSize.height / cut.rows);

  /// Outline of one piece, built once and kept.
  ///
  /// §8 warns about per-frame cost at 400+ pieces. Each outline is four cubic
  /// beziers, and rebuilding every visible one on every frame was the most
  /// obvious waste in the painter. The cell size is fixed for the life of a
  /// session, so this cache effectively never invalidates.
  final Map<int, Path> _pathCache = {};
  Size? _pathCacheCell;

  Path piecePath(int index) {
    final cell = cellSize;
    if (_pathCacheCell != cell) {
      _pathCache.clear();
      _pathCacheCell = cell;
    }
    return _pathCache.putIfAbsent(
      index,
      () => PieceShape.pathFor(
        edges: cut.edgesFor(index),
        cell: cell,
        tab: PieceShape.tabSizeFor(cell),
        wander: cut.cornersFor(index),
      ),
    );
  }

  final Map<int, Map<PieceSide, Path>> _sideCache = {};

  /// One side of a piece's outline, cached alongside [piecePath] for the same
  /// reason: four cubics per side per piece per frame is exactly the waste §8
  /// warns about at 400+ pieces.
  Path sidePath(int index, PieceSide side) {
    final cell = cellSize;
    if (_pathCacheCell != cell) {
      _pathCache.clear();
      _sideCache.clear();
      _pathCacheCell = cell;
    }
    return (_sideCache[index] ??= {}).putIfAbsent(
      side,
      () => PieceShape.sidePath(
        edges: cut.edgesFor(index),
        cell: cell,
        tab: PieceShape.tabSizeFor(cell),
        side: side,
        wander: cut.cornersFor(index),
      ),
    );
  }

  /// The piece on the other side of [side], or null when that side is the
  /// puzzle's outer frame and there is nothing beyond it.
  int? neighbourOf(int index, PieceSide side) {
    final r = index ~/ cut.cols;
    final c = index % cut.cols;
    return switch (side) {
      PieceSide.top => r > 0 ? index - cut.cols : null,
      PieceSide.bottom => r < cut.rows - 1 ? index + cut.cols : null,
      PieceSide.left => c > 0 ? index - 1 : null,
      PieceSide.right => c < cut.cols - 1 ? index + 1 : null,
    };
  }

  /// Is this side of a placed piece butted up against another placed piece?
  ///
  /// Joined sides are drawn away to nothing so the picture runs continuously
  /// across them; every other side is still an exposed edge and is lit like
  /// one.
  bool isJoined(int index, PieceSide side) {
    final n = neighbourOf(index, side);
    return n != null && pieces[n].placed;
  }

  /// Where a piece belongs when correctly placed.
  Offset homeOf(int index) => Offset(
        (index % cut.cols) * cellSize.width,
        (index ~/ cut.cols) * cellSize.height,
      );

  int get placedCount => pieces.where((p) => p.placed).length;

  double get progress =>
      cut.pieceCount == 0 ? 0 : placedCount / cut.pieceCount;

  bool get isSolved => placedCount == cut.pieceCount;

  /// §8: snap tolerance as a percentage of piece size.
  ///
  /// Set from the player's own setting when the board builds. It was hardcoded
  /// before, so the slider in Settings moved nothing.
  double snapFraction = 0.25;

  double get snapTolerance =>
      math.min(cellSize.width, cellSize.height) * snapFraction;

  List<int> get trayVisible => edgesOnly
      ? [for (final i in tray) if (cut.isEdgePiece(i)) i]
      : tray;

  /// Everything currently moving with [index].
  List<Piece> groupOf(int index) {
    final group = pieces[index].group;
    return [for (final p in pieces) if (p.group == group) p];
  }

  /// Drops a piece onto the board at [position], joining it to the picture if
  /// it is close enough to home. Returns true when it snapped into place.
  /// Drops a piece, locking it home if it landed close enough.
  ///
  /// [minimumSnap] is a floor in board units. A fraction of the piece is the
  /// right rule for big pieces and a hopeless one for small: at 405 pieces the
  /// target came out around eight screen pixels, well under a fingertip, so a
  /// piece dropped exactly where it belonged simply sat there. The board passes
  /// a floor worth a comfortable touch target at the current zoom.
  bool dropOnBoard(int index, Offset position, {double minimumSnap = 0}) {
    final piece = pieces[index];
    // Leaving the tray is unconditional: wherever it lands, it is on the board
    // now. §8 forbids springing it back.
    tray.remove(index);
    final delta = clampToBoard(index, position) - piece.position;

    // Move the whole group so joined pieces stay joined.
    for (final member in groupOf(index)) {
      member.position += delta;
    }

    final home = homeOf(index);
    final tolerance = math.max(snapTolerance, minimumSnap);
    if ((piece.position - home).distance <= tolerance) {
      final correction = home - piece.position;
      for (final member in groupOf(index)) {
        member.position += correction;
        member.placed = true;
        tray.remove(member.index);
      }
      _mergeNeighbours(index);
      return true;
    }

    return false;
  }

  /// Keeps a piece on the mat.
  ///
  /// A piece slid past the edge of the picture ends up under the chrome with
  /// nothing to grab, and the only way out of the board is back into the
  /// drawer. The whole group is considered, so joined pieces are never pulled
  /// apart by the clamp.
  Offset clampToBoard(int index, Offset position) {
    final cell = cellSize;
    final members = groupOf(index);
    final origin = pieces[index].position;

    // How far the group already extends around this piece.
    var minDx = 0.0, minDy = 0.0, maxDx = 0.0, maxDy = 0.0;
    for (final member in members) {
      final rel = member.position - origin;
      if (rel.dx < minDx) minDx = rel.dx;
      if (rel.dy < minDy) minDy = rel.dy;
      if (rel.dx > maxDx) maxDx = rel.dx;
      if (rel.dy > maxDy) maxDy = rel.dy;
    }

    final lowX = -minDx;
    final highX = boardSize.width - cell.width - maxDx;
    final lowY = -minDy;
    final highY = boardSize.height - cell.height - maxDy;

    return Offset(
      highX < lowX ? lowX : position.dx.clamp(lowX, highX),
      highY < lowY ? lowY : position.dy.clamp(lowY, highY),
    );
  }

  /// Puts a loose piece back in the tray.
  ///
  /// Inserted in piece order rather than appended, so the tray a player has
  /// been scanning stays in the arrangement they learned — §8's rule about
  /// never reordering the tray under them cuts both ways.
  void returnToTray(int index) {
    if (pieces[index].placed) return;
    if (tray.contains(index)) return;
    final at = tray.indexWhere((i) => i > index);
    if (at < 0) {
      tray.add(index);
    } else {
      tray.insert(at, index);
    }
    pieces[index].position = Offset.zero;
  }

  /// Joins a newly placed piece to any adjacent placed piece, so they move as
  /// one from then on.
  void _mergeNeighbours(int index) {
    final r = index ~/ cut.cols;
    final c = index % cut.cols;
    final targets = <int>[
      if (c > 0) index - 1,
      if (c < cut.cols - 1) index + 1,
      if (r > 0) index - cut.cols,
      if (r < cut.rows - 1) index + cut.cols,
    ];
    final group = pieces[index].group;
    for (final n in targets) {
      if (!pieces[n].placed) continue;
      final other = pieces[n].group;
      if (other == group) continue;
      for (final p in pieces) {
        if (p.group == other) p.group = group;
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'imagePath': imagePath,
        'thumbnailPath': thumbnailPath,
        'imageWidth': imageWidth,
        'imageHeight': imageHeight,
        'rows': cut.rows,
        'cols': cut.cols,
        'verticalTabs': [for (final b in cut.verticalTabs) b ? '1' : '0'].join(),
        'horizontalTabs':
            [for (final b in cut.horizontalTabs) b ? '1' : '0'].join(),
        'boardWidth': boardSize.width,
        'boardHeight': boardSize.height,
        'pieces': [
          for (final p in pieces)
            '${p.position.dx.toStringAsFixed(1)},'
                '${p.position.dy.toStringAsFixed(1)},'
                '${p.group},${p.placed ? 1 : 0}',
        ],
        'tray': tray,
        'edgesOnly': edgesOnly,
        'preview': preview.name,
      };

  static JigsawState fromJson(Map<String, dynamic> json) {
    final cut = JigsawCut(
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      verticalTabs: [
        for (final ch in (json['verticalTabs'] as String).split('')) ch == '1',
      ],
      horizontalTabs: [
        for (final ch in (json['horizontalTabs'] as String).split('')) ch == '1',
      ],
    );

    final pieces = <Piece>[];
    final raw = (json['pieces'] as List).cast<String>();
    for (var i = 0; i < raw.length; i++) {
      final parts = raw[i].split(',');
      pieces.add(Piece(
        index: i,
        position: Offset(double.parse(parts[0]), double.parse(parts[1])),
        group: int.parse(parts[2]),
        placed: parts[3] == '1',
      ));
    }

    final state = JigsawState(
      imagePath: json['imagePath'] as String,
      thumbnailPath: json['thumbnailPath'] as String?,
      imageWidth: json['imageWidth'] as int,
      imageHeight: json['imageHeight'] as int,
      cut: cut,
      boardSize: Size(
        (json['boardWidth'] as num).toDouble(),
        (json['boardHeight'] as num).toDouble(),
      ),
      pieces: pieces,
      tray: (json['tray'] as List).cast<int>(),
      edgesOnly: json['edgesOnly'] as bool? ?? false,
      // Sessions saved before the three-way cycle stored a bool, and what it
      // drew was the faded wash — which is now `guide`.
      preview: json.containsKey('preview')
          ? PreviewMode.parse(json['preview'] as String?)
          : ((json['showPreview'] as bool? ?? false)
              ? PreviewMode.guide
              : PreviewMode.off),
    );

    // Rescue anything an older build let slide off the picture. A piece parked
    // past the edge sits under the chrome with nothing to take hold of, and no
    // amount of panning brings it back — it is simply lost. Only loose pieces
    // need this: a placed one is at its home by definition, and joined pieces
    // are always placed, so each of these is a group of one.
    for (final piece in state.pieces) {
      if (piece.placed) continue;
      if (state.tray.contains(piece.index)) continue;
      piece.position = state.clampToBoard(piece.index, piece.position);
    }
    return state;
  }
}
