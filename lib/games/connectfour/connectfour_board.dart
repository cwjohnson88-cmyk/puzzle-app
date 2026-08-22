import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'connectfour_game.dart';

/// A disc mid-fall: the parent animates [t] from 0 (top) to 1 (resting).
@immutable
class C4Drop {
  final int col;
  final int row;
  final int player;
  final double t;

  const C4Drop({
    required this.col,
    required this.row,
    required this.player,
    required this.t,
  });
}

/// The board itself: the coloured bracket, the sockets, the coins, the falling
/// disc, the column the finger is on, and the winning four.
///
/// Plain tap input — a tap anywhere in a column drops there — so it never needed
/// the pan-recogniser gymnastics the dragging boards did. Geometry is one square
/// cell repeated 7×6, centred in whatever space it is given.
///
/// Every cell reads as a socket punched into the board, not a disc painted on
/// it: a recessed "well" tone fills each hole, the coin is inset so a hairline
/// of that well shows around it, and a moulded lip is drawn at the rim. That
/// construction — not gloss or 3D — is what makes a flat board read as a real
/// Connect Four frame.
class ConnectFourBoard extends StatefulWidget {
  final ConnectFourState state;
  final Color boardColor;
  final Color coinOne;
  final Color coinTwo;

  /// Whether taps drop a coin. False while the computer thinks, during the fall
  /// animation, and once the game is over.
  final bool interactive;

  /// The colour of the coin the current player would drop, for the ghost
  /// preview above the pressed column. Null hides the preview.
  final Color? previewColor;

  /// The disc currently falling, or null.
  final C4Drop? drop;

  /// 0..1 pulse for the winning four, driven by the parent.
  final double winPulse;

  final ValueChanged<int> onColumnTap;

  const ConnectFourBoard({
    super.key,
    required this.state,
    required this.boardColor,
    required this.coinOne,
    required this.coinTwo,
    required this.interactive,
    required this.onColumnTap,
    this.previewColor,
    this.drop,
    this.winPulse = 0,
  });

  @override
  State<ConnectFourBoard> createState() => _ConnectFourBoardState();
}

class _ConnectFourBoardState extends State<ConnectFourBoard> {
  int? _pressedCol;

  int _colAt(double dx, double cell) =>
      (dx / cell).floor().clamp(0, kC4Cols - 1);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = math.min(
          constraints.maxWidth / kC4Cols,
          constraints.maxHeight / kC4Rows,
        );
        final w = cell * kC4Cols;
        final h = cell * kC4Rows;

        void press(double dx) {
          if (!widget.interactive) return;
          final c = _colAt(dx, cell);
          if (c != _pressedCol) setState(() => _pressedCol = c);
        }

        void release(double dx) {
          final c = _colAt(dx, cell);
          setState(() => _pressedCol = null);
          if (widget.interactive && widget.state.canDrop(c)) {
            widget.onColumnTap(c);
          }
        }

        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => press(d.localPosition.dx),
              onTapUp: (d) => release(d.localPosition.dx),
              onTapCancel: () => setState(() => _pressedCol = null),
              child: CustomPaint(
                size: Size(w, h),
                painter: _C4Painter(
                  state: widget.state,
                  cell: cell,
                  boardColor: widget.boardColor,
                  coinOne: widget.coinOne,
                  coinTwo: widget.coinTwo,
                  previewColor: widget.previewColor,
                  pressedCol: _pressedCol,
                  drop: widget.drop,
                  winPulse: widget.winPulse,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _C4Painter extends CustomPainter {
  final ConnectFourState state;
  final double cell;
  final Color boardColor;
  final Color coinOne;
  final Color coinTwo;
  final Color? previewColor;
  final int? pressedCol;
  final C4Drop? drop;
  final double winPulse;

  _C4Painter({
    required this.state,
    required this.cell,
    required this.boardColor,
    required this.coinOne,
    required this.coinTwo,
    required this.previewColor,
    required this.pressedCol,
    required this.drop,
    required this.winPulse,
  });

  /// The win highlight is a warm off-white rather than paper-white, which reads
  /// as a glow rather than a printed stripe.
  static const Color _winGlow = Color(0xFFFFF4DE);

  Color _coinColor(int player) => player == 1 ? coinOne : coinTwo;

  /// Lightness-shifted board colour, for the frame's own highlights and shadows.
  static Color _shift(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// The recessed socket tone: the board colour taken darker and a touch less
  /// saturated, so every hole reads as a muted cool well rather than a bright
  /// disc — the single thing that made the flat board read as a diagram before.
  static Color _well(Color board) {
    final hsl = HSLColor.fromColor(board);
    return hsl
        .withLightness((hsl.lightness * 0.46).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation * 0.6).clamp(0.0, 1.0))
        .toColor();
  }

  Offset _center(int row, int col) =>
      Offset((col + 0.5) * cell, (row + 0.5) * cell);

  @override
  void paint(Canvas canvas, Size size) {
    // Holes are widened toward the reference's dense grid, and the coin is inset
    // so a hairline of the socket shows around every placed disc.
    final hole = cell * 0.42;
    final coin = hole * 0.9;
    final wellColor = _well(boardColor);
    final board = Offset.zero & size;
    final winning = state.winningLine.toSet();

    // The bracket slab. No cast shadow (§5.1) — depth comes from the recessed
    // sockets, not from lifting the whole board off the surface.
    final slab = RRect.fromRectAndRadius(board, Radius.circular(cell * 0.18));
    canvas.drawRRect(slab, Paint()..color = boardColor);
    canvas.drawRRect(
      slab.deflate(cell * 0.03),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.05
        ..color = _shift(boardColor, -0.06),
    );

    // The column the finger is on: lighten the frame over its whole height.
    if (pressedCol != null) {
      final rect = Rect.fromLTWH(pressedCol! * cell, 0, cell, size.height);
      canvas.drawRect(rect, Paint()..color = _shift(boardColor, 0.10));
    }

    // Pass 1 — every cell as an empty socket.
    for (var r = 0; r < kC4Rows; r++) {
      for (var c = 0; c < kC4Cols; c++) {
        _paintHole(canvas, _center(r, c), hole, wellColor);
      }
    }

    // Ghost preview at the top of the pressed column.
    if (previewColor != null &&
        pressedCol != null &&
        state.canDrop(pressedCol!)) {
      _paintCoin(
        canvas,
        _center(0, pressedCol!),
        coin,
        previewColor!.withValues(alpha: 0.5),
      );
    }

    // The winning four: a soft, feathered glow BEHIND each winning coin, so the
    // highlight hugs the four discs. A single hard capsule threaded through the
    // centres read as a highlighter stripe, with white lozenges poking out of
    // the gaps where round coins tangent; overlapping per-coin glows merge into
    // one warm halo that follows the coins instead.
    if (winning.isNotEmpty) {
      final glowRadius = coin * 1.5;
      final alpha = 0.85 * (0.62 + 0.38 * winPulse);
      for (final index in winning) {
        final c = _center(index ~/ kC4Cols, index % kC4Cols);
        canvas.drawCircle(
          c,
          glowRadius,
          Paint()
            ..shader = RadialGradient(
              colors: [
                _winGlow.withValues(alpha: alpha),
                _winGlow.withValues(alpha: alpha),
                _winGlow.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.42, 1.0],
            ).createShader(Rect.fromCircle(center: c, radius: glowRadius)),
        );
      }
    }

    // Pass 2 — the coins, on top of the halo.
    for (var r = 0; r < kC4Rows; r++) {
      for (var c = 0; c < kC4Cols; c++) {
        final v = state.cellAt(r, c);
        if (v == c4Empty) continue;
        final isFalling = drop != null && drop!.col == c && drop!.row == r;
        if (isFalling) continue; // drawn separately, mid-fall
        _paintCoin(
          canvas,
          _center(r, c),
          coin,
          _coinColor(v),
          winning: winning.contains(ConnectFourState.indexOf(r, c)),
        );
      }
    }

    // The falling disc, drawn last so it passes in front of the frame.
    if (drop != null) {
      final restY = _center(drop!.row, drop!.col).dy;
      final startY = -cell * 0.5;
      final t = drop!.t.clamp(0.0, 1.0);
      final eased = t * t; // gravity: accelerate down
      var y = startY + (restY - startY) * eased;
      if (t > 0.86) {
        final bounce = (t - 0.86) / 0.14;
        y = restY - cell * 0.10 * math.sin(bounce * math.pi);
      }
      _paintCoin(
        canvas,
        Offset(_center(drop!.row, drop!.col).dx, y),
        coin,
        _coinColor(drop!.player),
      );
    }
  }

  /// One empty socket: the recessed well, then a moulded lip lit along the top
  /// and shadowed along the bottom (both from the board colour), so the rim
  /// reads as physical moulding in either theme.
  void _paintHole(Canvas canvas, Offset center, double radius, Color wellColor) {
    canvas.drawCircle(center, radius, Paint()..color = wellColor);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final rimWidth = radius * 0.16;
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimWidth
        ..color = _shift(boardColor, 0.12),
    );
    canvas.drawArc(
      rect,
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimWidth
        ..color = _shift(boardColor, -0.16),
    );
  }

  void _paintCoin(
    Canvas canvas,
    Offset center,
    double radius,
    Color color, {
    bool winning = false,
  }) {
    canvas.drawCircle(center, radius, Paint()..color = color);
    // Highlight and rim are derived from the coin itself, so they theme with the
    // player's chosen colour rather than being hardcoded white/black.
    final highlight = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.4),
        radius: 0.95,
        colors: [
          _shift(color, 0.16).withValues(alpha: 0.9),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, highlight);
    // Inner concentric ring — the classic checker face.
    canvas.drawCircle(
      center,
      radius * 0.60,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.12
        ..color = _shift(color, -0.10).withValues(alpha: 0.6),
    );
    // Outer rim.
    final rim = math.max(1.0, radius * 0.08);
    canvas.drawCircle(
      center,
      radius - rim / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rim
        ..color = _shift(color, -0.22),
    );
    if (winning) {
      // A clean warm rim on the winning coins, sitting on the glow behind them.
      canvas.drawCircle(
        center,
        radius - rim / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rim * 1.4
          ..color = _winGlow.withValues(alpha: 0.8 + 0.2 * winPulse),
      );
    }
  }

  // The painter holds a reference to the LIVE, mutated state object, so a
  // field-by-field diff against `old` would compare it with itself and miss
  // every move. The board only rebuilds on a move or an animation tick, so
  // repainting on each rebuild is both correct and cheap.
  @override
  bool shouldRepaint(_C4Painter old) => true;
}
