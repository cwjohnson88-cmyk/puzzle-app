import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'jigsaw_module.dart';

/// Loads the picture, then hands off to the board.
class JigsawBoardHost extends StatefulWidget {
  final JigsawModule module;
  final GameSession session;

  const JigsawBoardHost({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<JigsawBoardHost> createState() => _JigsawBoardHostState();
}

class _JigsawBoardHostState extends State<JigsawBoardHost> {
  ui.Image? _image;
  String? _error;

  JigsawState get _state => widget.session.boardState as JigsawState;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final file = File(_state.imagePath);
      if (!file.existsSync()) {
        setState(() => _error = 'The picture for this puzzle is missing.');
        return;
      }
      final bytes = await file.readAsBytes();
      final decoded = await decodeImageFromList(bytes);
      if (!mounted) return;
      setState(() => _image = decoded);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Text(_error!, style: TextStyle(color: t.textSecondary)),
        ),
      );
    }
    final image = _image;
    if (image == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return JigsawBoard(
      module: widget.module,
      session: widget.session,
      image: image,
    );
  }
}

class JigsawBoard extends StatefulWidget {
  final JigsawModule module;
  final GameSession session;
  final ui.Image image;

  const JigsawBoard({
    super.key,
    required this.module,
    required this.session,
    required this.image,
  });

  @override
  State<JigsawBoard> createState() => _JigsawBoardState();
}

class _JigsawBoardState extends State<JigsawBoard> {
  /// Identifies the play surface so a screen position can be converted into
  /// board coordinates. Drags start in two different places — on the board and
  /// in the tray — and the tray does not share the board's coordinate space,
  /// so everything is passed around as a GLOBAL position and converted here,
  /// once. Passing a tray drag's global position to a board-local conversion
  /// offset every dropped piece by the height of the app bar.
  final GlobalKey _surfaceKey = GlobalKey();

  /// How far in the player may zoom. Six times is what makes a 400-piece
  /// puzzle workable on a phone, where a piece is otherwise a few pixels wide.
  static const double maxZoomFactor = 6.0;

  /// The floor is the size the board opened at — the picture fitted to the
  /// screen. Zooming OUT past that would shrink the puzzle into a corner and
  /// serves no purpose, so the fitted size is as small as it goes.
  double _minScale = 0.05;

  /// Board-space scale and offset for the play area. Set once to fit, then
  /// owned by the player.
  double _scale = 1;
  Offset _pan = Offset.zero;
  bool _viewInitialised = false;
  Size? _lastViewport;

  final GlobalKey _trayKey = GlobalKey();

  int? _dragging;
  Offset _dragPosition = Offset.zero;
  Offset _dragGlobal = Offset.zero;

  JigsawState get _state => widget.session.boardState as JigsawState;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  /// Logical pixels of slack a drop is allowed, converted to board units at
  /// the current zoom. Roughly half a fingertip.
  static const double _snapFloor = 26.0;

  T? _setting<T>(GameSetting setting) {
    try {
      return widget.module.shell.settingValue<T>(widget.module.id, setting);
    } catch (_) {
      // A board built without a bound shell (widget tests) keeps the default.
      return null;
    }
  }

  /// Screen position -> board coordinates.
  Offset _toBoard(Offset global) {
    final box = _surfaceKey.currentContext?.findRenderObject() as RenderBox?;
    final local = box == null ? global : box.globalToLocal(global);
    return (local - _pan) / _scale;
  }

  void _startDrag(int index, Offset globalPosition) {
    setState(() {
      _dragging = index;
      _dragGlobal = globalPosition;
      _dragPosition = _toBoard(globalPosition);
    });
  }

  void _updateDrag(Offset globalPosition) {
    if (_dragging == null) return;
    setState(() {
      _dragGlobal = globalPosition;
      _dragPosition = _toBoard(globalPosition);
    });
  }

  /// True when the pointer is over the tray rather than the board.
  bool _overTray(Offset global) {
    final box = _trayKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return false;
    final local = box.globalToLocal(global);
    return local.dx >= 0 &&
        local.dy >= 0 &&
        local.dx <= box.size.width &&
        local.dy <= box.size.height;
  }

  void _endDrag() {
    final index = _dragging;
    if (index == null) return;

    // Dropped back over the drawer: put it away. It used to slide behind the
    // tray instead, which looked like the piece had been swallowed.
    if (_overTray(_dragGlobal)) {
      _state.returnToTray(index);
      setState(() => _dragging = null);
      widget.session.markChanged();
      return;
    }

    final cell = _state.cellSize;
    // Drop by the piece's top-left, with the grab point treated as its centre.
    final target = _dragPosition - Offset(cell.width / 2, cell.height / 2);

    // dropOnBoard already takes it out of the tray whether or not it snapped:
    // §8 says never move an unplaced piece without the player asking, so a
    // piece that missed stays exactly where it was dropped.
    // A snap target worth a fingertip, whatever the zoom or piece count.
    _state.snapFraction =
        _setting<double>(JigsawModule.snapTolerance) ?? _state.snapFraction;
    _state.dropOnBoard(index, target, minimumSnap: _snapFloor / _scale);

    setState(() => _dragging = null);
    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  /// Topmost loose piece under a board-space point.
  int? _pieceAt(Offset board) {
    final cell = _state.cellSize;
    for (var i = _state.pieces.length - 1; i >= 0; i--) {
      final piece = _state.pieces[i];
      if (piece.placed) continue;
      if (_state.tray.contains(piece.index)) continue;
      final rect = Rect.fromLTWH(
        piece.position.dx,
        piece.position.dy,
        cell.width,
        cell.height,
      );
      if (rect.contains(board)) return piece.index;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Only on the first layout, and again if the window changes
              // shape. After that the view belongs to the player.
              if (!_viewInitialised || _lastViewport != constraints.biggest) {
                _lastViewport = constraints.biggest;
                _fitBoard(constraints.biggest);
                _viewInitialised = true;
              }
              return ClipRect(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // onScale subsumes pan, so one recogniser handles dragging a
                  // piece, dragging the view, and pinching. Using both onPan
                  // and onScale would have them fight over the same pointers.
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: (_) => _onScaleEnd(),
                  child: CustomPaint(
                    key: _surfaceKey,
                    size: constraints.biggest,
                    painter: _BoardPainter(
                      state: _state,
                      image: widget.image,
                      scale: _scale,
                      pan: _pan,
                      tokens: t,
                      dragging: _dragging,
                      dragPosition: _dragPosition,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        _Tray(
          key: _trayKey,
          state: _state,
          image: widget.image,
          tokens: t,
          sizeLabel: widget.module.shell
              .settingValue<Object>(
                widget.module.id,
                JigsawModule.trayPieceSize,
              )
              .toString(),
          onCycleSize: () {
            final choices = JigsawModule.trayPieceSize.choices!;
            final current = widget.module.shell
                .settingValue<Object>(
                  widget.module.id,
                  JigsawModule.trayPieceSize,
                )
                .toString();
            final next =
                choices[(choices.indexOf(current) + 1) % choices.length];
            widget.module.shell.setSettingValue(
              widget.module.id,
              JigsawModule.trayPieceSize,
              next,
            );
          },
          tileSize: JigsawModule.trayTileFor(
            widget.module.shell.settingValue<Object>(
              widget.module.id,
              JigsawModule.trayPieceSize,
            ),
          ),
          onPieceDragStart: (index, global) {
            if (!_state.preview.allowsPlacing) return;
            _startDrag(index, global);
          },
          onPieceDragUpdate: _updateDrag,
          onPieceDragEnd: _endDrag,
          onToggleEdges: () {
            setState(() => _state.edgesOnly = !_state.edgesOnly);
            widget.session.markChanged();
          },
          onCyclePreview: () {
            setState(() => _state.preview = _state.preview.next);
            widget.session.markChanged();
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------- gestures

  /// Where a pinch started, so zooming keeps the point under the fingers put.
  double _scaleAtGestureStart = 1;
  Offset _panAtGestureStart = Offset.zero;
  Offset _focalAtGestureStart = Offset.zero;
  bool _panningView = false;

  void _onScaleStart(ScaleStartDetails d) {
    _scaleAtGestureStart = _scale;
    _panAtGestureStart = _pan;
    _focalAtGestureStart = d.focalPoint;

    if (d.pointerCount == 1 && _state.preview.allowsPlacing) {
      final index = _pieceAt(_toBoard(d.focalPoint));
      if (index != null) {
        _startDrag(index, d.focalPoint);
        _panningView = false;
        return;
      }
    }
    // Empty space, or two fingers: the gesture moves the view, not a piece.
    _panningView = true;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (!_panningView && _dragging != null) {
      _updateDrag(d.focalPoint);
      return;
    }

    setState(() {
      final wanted = (_scaleAtGestureStart * d.scale)
          .clamp(_minScale, _minScale * maxZoomFactor);
      // Keep whatever was under the focal point anchored there while zooming;
      // without this the board slides away from the fingers.
      final surface = _surfaceKey.currentContext?.findRenderObject() as RenderBox?;
      final startLocal = surface == null
          ? _focalAtGestureStart
          : surface.globalToLocal(_focalAtGestureStart);
      final nowLocal =
          surface == null ? d.focalPoint : surface.globalToLocal(d.focalPoint);

      final anchor = (startLocal - _panAtGestureStart) / _scaleAtGestureStart;
      _scale = wanted;
      _pan = _clampPan(nowLocal - anchor * _scale, _scale);
    });
  }

  void _onScaleEnd() {
    if (!_panningView && _dragging != null) {
      _endDrag();
    }
    _panningView = false;
  }

  /// Keeps the mat covering the viewport.
  ///
  /// At the opening size the picture fits, so both axes are centred and the
  /// board cannot be nudged around — a puzzle that already fits the screen has
  /// nowhere to go. Zoom in and the axis that now overflows becomes draggable,
  /// stopping at the edges so the mat never slides off into nothing.
  Offset _clampPan(Offset pan, double scale) {
    final viewport = _lastViewport;
    if (viewport == null) return pan;
    final width = _state.boardSize.width * scale;
    final height = _state.boardSize.height * scale;
    return Offset(
      width <= viewport.width
          ? (viewport.width - width) / 2
          : pan.dx.clamp(viewport.width - width, 0.0),
      height <= viewport.height
          ? (viewport.height - height) / 2
          : pan.dy.clamp(viewport.height - height, 0.0),
    );
  }

  /// Opens the picture at full size — fitted to the play area — and makes that
  /// the smallest it can be.
  void _fitBoard(Size available) {
    final board = _state.boardSize;
    if (board.width <= 0 || board.height <= 0) return;
    final byWidth = available.width / board.width;
    final byHeight = available.height / board.height;
    _minScale = byWidth < byHeight ? byWidth : byHeight;
    _scale = _minScale;
    _pan = Offset(
      (available.width - board.width * _scale) / 2,
      (available.height - board.height * _scale) / 2,
    );
  }
}

/// Light along the top-left of an edge, dark along the bottom-right.
///
/// Must be called inside a clip to the piece: half of each stroke falls outside
/// the outline and is thrown away, which is what turns a line into a lip.
void _bevel(Canvas canvas, List<Path> outlines, double tab) {
  if (outlines.isEmpty) return;
  final width = math.max(1.0, tab * 0.22);
  for (final (offset, color) in [
    (-width * 0.55, const Color(0x66FFFFFF)),
    (width * 0.55, const Color(0x4D000000)),
  ]) {
    canvas.save();
    canvas.translate(offset, offset);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    for (final outline in outlines) {
      canvas.drawPath(outline, paint);
    }
    canvas.restore();
  }
}

class _BoardPainter extends CustomPainter {
  final JigsawState state;
  final ui.Image image;
  final double scale;
  final Offset pan;
  final PuzzleTokens tokens;
  final int? dragging;
  final Offset dragPosition;

  _BoardPainter({
    required this.state,
    required this.image,
    required this.scale,
    required this.pan,
    required this.tokens,
    required this.dragging,
    required this.dragPosition,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(pan.dx, pan.dy);
    canvas.scale(scale);

    final board = Rect.fromLTWH(0, 0, state.boardSize.width, state.boardSize.height);

    // The tray of the assembled picture: a faint frame so the player knows
    // where the puzzle goes.
    canvas.drawRect(
      board,
      Paint()..color = tokens.surfaceRaised,
    );
    if (state.preview != PreviewMode.off) {
      // Full colour when the player asked to look at the picture; a faint wash
      // when they asked for a guide to build on top of.
      final opacity = state.preview == PreviewMode.full ? 1.0 : 0.30;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        board,
        Paint()
          ..isAntiAlias = true
          ..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
    canvas.drawRect(
      board,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 / scale
        ..color = tokens.gridLineStrong,
    );

    for (final piece in state.pieces) {
      if (state.tray.contains(piece.index)) continue;
      if (piece.index == dragging) continue;
      _drawPiece(canvas, piece.index, piece.position, placed: piece.placed);
    }

    if (dragging != null) {
      final cell = state.cellSize;
      _drawPiece(
        canvas,
        dragging!,
        dragPosition - Offset(cell.width / 2, cell.height / 2),
        placed: false,
        lifted: true,
      );
    }

    canvas.restore();
  }

  /// Draws one piece.
  ///
  /// A loose piece gets the treatment a real one has: it sits above the mat on
  /// a soft shadow, catches light across its face, and is bevelled bright along
  /// the top-left and dark along the bottom-right. A piece that has clicked
  /// into the picture gets none of it — no bevel, no sheen, not even an
  /// outline — so joined pieces melt into one continuous image, which is
  /// exactly the reward for having placed them.
  void _drawPiece(
    Canvas canvas,
    int index,
    Offset position, {
    required bool placed,
    bool lifted = false,
  }) {
    final cell = state.cellSize;
    final tab = PieceShape.tabSizeFor(cell);
    // The surface is inset by the margin, not the tab: a corner that has
    // wandered carries its tab further out than the tab depth alone.
    final margin = PieceShape.marginFor(cell);
    final path = state.piecePath(index);
    final extent =
        Rect.fromLTWH(0, 0, cell.width + margin * 2, cell.height + margin * 2);

    // A piece still in hand or loose on the mat is an object: lit all the way
    // round. One that has clicked into the picture is only an object where it
    // still borders empty space — a side butted up against another placed
    // piece is drawn away to nothing so the picture runs straight across it.
    final open = placed
        ? [
            for (final side in PieceSide.values)
              if (state.neighbourOf(index, side) != null &&
                  !state.isJoined(index, side))
                state.sidePath(index, side),
          ]
        : const <Path>[];
    // The puzzle's outer frame is a straight cut, not a lip: it gets a clean
    // hard line and no bevel.
    final frame = placed
        ? [
            for (final side in PieceSide.values)
              if (state.neighbourOf(index, side) == null)
                state.sidePath(index, side),
          ]
        : const <Path>[];

    canvas.save();
    canvas.translate(position.dx - margin, position.dy - margin);

    if (!placed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = Color(lifted ? 0x66000000 : 0x26000000)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            (lifted ? 7.0 : 2.5) / scale,
          ),
      );
    } else {
      // Exposed sides of a placed piece still cast a little shadow onto the
      // bare mat beside them. Joined sides cast none, which is what makes a
      // completed region read as one surface.
      for (final side in open) {
        canvas.drawPath(
          side,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, tab * 0.16)
            ..color = const Color(0x1F000000)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.0 / scale),
        );
      }
    }

    canvas.save();
    canvas.clipPath(path);

    // Source rectangle for this piece, widened by the tab margin so an outward
    // tab carries the picture that belongs on it.
    final sx = image.width / state.boardSize.width;
    final sy = image.height / state.boardSize.height;
    final home = state.homeOf(index);
    final src = Rect.fromLTWH(
      (home.dx - margin) * sx,
      (home.dy - margin) * sy,
      extent.width * sx,
      extent.height * sy,
    );
    canvas.drawImageRect(image, src, extent, Paint()..isAntiAlias = true);

    if (!placed) {
      // A sheen across the face, brightest where the light would fall. Only on
      // a loose piece: a gradient per piece across an assembled region would
      // read as patchwork, which is the opposite of the point.
      canvas.drawRect(
        extent,
        Paint()
          ..shader = ui.Gradient.linear(
            extent.topLeft,
            extent.bottomRight,
            const [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x1F000000)],
            const [0.0, 0.52, 1.0],
          ),
      );
    }

    // Bevel: the stroke is clipped to the piece, so only the inner half of it
    // lands and the edge reads as a rounded lip rather than a border. A loose
    // piece is bevelled all the way round; a placed one only along the sides
    // that still face empty space.
    _bevel(canvas, placed ? open : [path], tab);

    canvas.restore();

    if (!placed) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 / scale
          ..color = tokens.gridLineStrong.withValues(alpha: 0.55),
      );
    }
    for (final side in frame) {
      canvas.drawPath(
        side,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 / scale
          ..color = tokens.gridLineStrong.withValues(alpha: 0.55),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}

/// §8's three interaction requirements live here: pieces render at a fixed
/// readable size regardless of board zoom, nothing reorders itself, and the
/// tray can be filtered to edges.
class _Tray extends StatelessWidget {
  final JigsawState state;
  final ui.Image image;
  final PuzzleTokens tokens;
  final double tileSize;
  final String sizeLabel;
  final VoidCallback onCycleSize;
  final void Function(int index, Offset local) onPieceDragStart;
  final ValueChanged<Offset> onPieceDragUpdate;
  final VoidCallback onPieceDragEnd;
  final VoidCallback onToggleEdges;
  final VoidCallback onCyclePreview;

  const _Tray({
    required this.state,
    required this.image,
    required super.key,
    required this.tokens,
    required this.tileSize,
    required this.sizeLabel,
    required this.onCycleSize,
    required this.onPieceDragStart,
    required this.onPieceDragUpdate,
    required this.onPieceDragEnd,
    required this.onToggleEdges,
    required this.onCyclePreview,
  });

  /// Header row plus the tile plus a little breathing room.
  static const double headerHeight = 34;
  static const double verticalPadding = 16;

  @override
  Widget build(BuildContext context) {
    final visible = state.trayVisible;

    return Container(
      height: headerHeight + tileSize + verticalPadding,
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        border: Border(top: BorderSide(color: tokens.gridLine)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: headerHeight,
            child: Row(
              children: [
                const SizedBox(width: Space.sm),
                Text(
                  '${state.placedCount}/${state.cut.pieceCount}',
                  style: Type.timer.copyWith(
                    fontSize: 13,
                    color: tokens.textSecondary,
                  ),
                ),
                const Spacer(),
                // The size control belongs here, on the drawer it resizes.
                // It is also in Settings, but nobody goes looking there for it.
                TextButton.icon(
                  onPressed: onCycleSize,
                  icon: Icon(Icons.photo_size_select_large,
                      size: 16, color: tokens.textSecondary),
                  label: Text(
                    sizeLabel,
                    style:
                        TextStyle(fontSize: 12, color: tokens.textSecondary),
                  ),
                ),
                TextButton.icon(
                  onPressed: onToggleEdges,
                  icon: Icon(
                    Icons.crop_square,
                    size: 16,
                    color: state.edgesOnly ? tokens.accent : tokens.textSecondary,
                  ),
                  label: Text(
                    'Edges',
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          state.edgesOnly ? tokens.accent : tokens.textSecondary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onCyclePreview,
                  icon: Icon(
                    switch (state.preview) {
                      PreviewMode.off => Icons.image_outlined,
                      PreviewMode.full => Icons.image,
                      PreviewMode.guide => Icons.layers_outlined,
                    },
                    size: 16,
                    color: state.preview == PreviewMode.off
                        ? tokens.textSecondary
                        : tokens.accent,
                  ),
                  label: Text(
                    // The label names what one more tap gets you, so the cycle
                    // is discoverable without a legend.
                    switch (state.preview) {
                      PreviewMode.off => 'Preview',
                      PreviewMode.full => 'Full',
                      PreviewMode.guide => 'Guide',
                    },
                    style: TextStyle(
                      fontSize: 12,
                      color: state.preview == PreviewMode.off
                          ? tokens.textSecondary
                          : tokens.accent,
                    ),
                  ),
                ),
                const SizedBox(width: Space.sm),
              ],
            ),
          ),
          Expanded(
            child: !state.preview.allowsPlacing
                ? Center(
                    child: Text(
                      'Showing the full picture — tap Full again to build on it',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: tokens.accent),
                    ),
                  )
                : visible.isEmpty
                ? Center(
                    child: Text(
                      state.edgesOnly
                          ? 'No edge pieces left'
                          : 'Tray is empty',
                      style: TextStyle(fontSize: 12, color: tokens.textDisabled),
                    ),
                  )
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                    itemCount: visible.length,
                    itemBuilder: (context, i) {
                      final index = visible[i];
                      return GestureDetector(
                        key: ValueKey('jigsaw-tray-$index'),
                        onPanStart: (d) =>
                            onPieceDragStart(index, d.globalPosition),
                        onPanUpdate: (d) =>
                            onPieceDragUpdate(d.globalPosition),
                        onPanEnd: (_) => onPieceDragEnd(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: SizedBox(
                            width: tileSize,
                            height: tileSize,
                            child: CustomPaint(
                              painter: _TrayPiecePainter(
                                state: state,
                                image: image,
                                index: index,
                                tokens: tokens,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _TrayPiecePainter extends CustomPainter {
  final JigsawState state;
  final ui.Image image;
  final int index;
  final PuzzleTokens tokens;

  _TrayPiecePainter({
    required this.state,
    required this.image,
    required this.index,
    required this.tokens,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cell = state.cellSize;
    final tab = PieceShape.tabSizeFor(cell);
    final margin = PieceShape.marginFor(cell);
    final full = Size(cell.width + margin * 2, cell.height + margin * 2);
    // Fixed readable size independent of board zoom (§8).
    final fit = size.width / (full.width > full.height ? full.width : full.height);

    canvas.save();
    canvas.scale(fit);

    final path = state.piecePath(index);
    final extent = Rect.fromLTWH(0, 0, full.width, full.height);

    // A piece waiting in the drawer is as loose as one on the mat, so it is lit
    // the same way: shadow under it, sheen across it, bevel all the way round.
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x26000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.5 / fit),
    );

    canvas.save();
    canvas.clipPath(path);

    final sx = image.width / state.boardSize.width;
    final sy = image.height / state.boardSize.height;
    final home = state.homeOf(index);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(
        (home.dx - margin) * sx,
        (home.dy - margin) * sy,
        full.width * sx,
        full.height * sy,
      ),
      extent,
      Paint()..isAntiAlias = true,
    );

    canvas.drawRect(
      extent,
      Paint()
        ..shader = ui.Gradient.linear(
          extent.topLeft,
          extent.bottomRight,
          const [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x1F000000)],
          const [0.0, 0.52, 1.0],
        ),
    );

    _bevel(canvas, [path], tab);
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 / fit
        ..color = tokens.gridLine,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrayPiecePainter old) =>
      old.index != index || old.state.placedCount != state.placedCount;
}
