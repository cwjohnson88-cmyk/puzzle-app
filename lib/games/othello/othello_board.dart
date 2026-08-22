import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'othello_game.dart';

/// A move in progress: the disc just placed pops in, and the [flipped] discs
/// turn over from [mover]'s opponent to [mover] as [t] runs 0..1.
@immutable
class OthelloAnim {
  final int placed;
  final Set<int> flipped;
  final int mover;
  final double t;

  const OthelloAnim({
    required this.placed,
    required this.flipped,
    required this.mover,
    required this.t,
  });
}

/// The Othello board: felt, grid, star points, discs, legal-move hints, the
/// last-move marker, and the flip animation. Plain tap input — a tap on a square
/// plays it — so no pan-recogniser gymnastics.
class OthelloBoard extends StatefulWidget {
  final OthelloState state;
  final Color feltColor;
  final Color darkColor;
  final Color lightColor;

  /// Whether taps place a disc, and whether the legal-move hints show.
  final bool interactive;
  final bool showHints;

  final OthelloAnim? anim;
  final ValueChanged<int> onTap;

  const OthelloBoard({
    super.key,
    required this.state,
    required this.feltColor,
    required this.darkColor,
    required this.lightColor,
    required this.interactive,
    required this.showHints,
    required this.onTap,
    this.anim,
  });

  @override
  State<OthelloBoard> createState() => _OthelloBoardState();
}

class _OthelloBoardState extends State<OthelloBoard> {
  int? _pressed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        final cell = side / kOthelloSize;

        int indexAt(Offset p) {
          final col = (p.dx / cell).floor().clamp(0, kOthelloSize - 1);
          final row = (p.dy / cell).floor().clamp(0, kOthelloSize - 1);
          return OthelloState.indexOf(row, col);
        }

        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                if (!widget.interactive) return;
                setState(() => _pressed = indexAt(d.localPosition));
              },
              onTapCancel: () => setState(() => _pressed = null),
              onTapUp: (d) {
                final i = indexAt(d.localPosition);
                setState(() => _pressed = null);
                if (widget.interactive) widget.onTap(i);
              },
              child: CustomPaint(
                size: Size(side, side),
                painter: _OthelloPainter(
                  state: widget.state,
                  cell: cell,
                  feltColor: widget.feltColor,
                  darkColor: widget.darkColor,
                  lightColor: widget.lightColor,
                  showHints: widget.showHints && widget.interactive,
                  pressed: _pressed,
                  anim: widget.anim,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OthelloPainter extends CustomPainter {
  final OthelloState state;
  final double cell;
  final Color feltColor;
  final Color darkColor;
  final Color lightColor;
  final bool showHints;
  final int? pressed;
  final OthelloAnim? anim;

  _OthelloPainter({
    required this.state,
    required this.cell,
    required this.feltColor,
    required this.darkColor,
    required this.lightColor,
    required this.showHints,
    required this.pressed,
    required this.anim,
  });

  static Color _shift(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  Color _discColor(int player) => player == oDark ? darkColor : lightColor;
  Offset _center(int index) => Offset(
        (index % kOthelloSize + 0.5) * cell,
        (index ~/ kOthelloSize + 0.5) * cell,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final radius = cell * 0.40;
    final board = Offset.zero & size;

    // Felt slab.
    canvas.drawRRect(
      RRect.fromRectAndRadius(board, Radius.circular(cell * 0.12)),
      Paint()..color = feltColor,
    );
    // Pressed square: a lighter felt patch.
    if (pressed != null) {
      final r = pressed! % kOthelloSize, c0 = pressed! ~/ kOthelloSize;
      canvas.drawRect(
        Rect.fromLTWH(r * cell, c0 * cell, cell, cell),
        Paint()..color = _shift(feltColor, 0.06),
      );
    }
    // Grid lines.
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, cell * 0.02)
      ..color = _shift(feltColor, -0.10);
    for (var i = 1; i < kOthelloSize; i++) {
      canvas.drawLine(Offset(i * cell, 0), Offset(i * cell, size.height), grid);
      canvas.drawLine(Offset(0, i * cell), Offset(size.width, i * cell), grid);
    }
    // The four star points, at the standard 2/6 intersections.
    final dot = Paint()..color = _shift(feltColor, -0.16);
    for (final rc in const [
      [2, 2],
      [2, 6],
      [6, 2],
      [6, 6],
    ]) {
      canvas.drawCircle(
        Offset(rc[1] * cell, rc[0] * cell),
        cell * 0.06,
        dot,
      );
    }

    // Legal-move hints for the side to move: a hollow RING in the mover's
    // colour, never a filled dot — a filled dot is indistinguishable from a
    // fixed star point, which is the one glyph a playable square must not share.
    if (showHints && state.isPlaying) {
      final hint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.16
        ..color = _discColor(state.current).withValues(alpha: 0.9);
      for (final m in state.legalMoves) {
        canvas.drawCircle(_center(m), radius * 0.56, hint);
      }
    }

    final a = anim;
    final flipping = a?.flipped ?? const <int>{};

    // Discs.
    for (var i = 0; i < kOthelloCells; i++) {
      final v = state.cells[i];
      if (v == oEmpty) continue;
      if (a != null && i == a.placed) {
        // Pop the newly placed disc in.
        final s = Curves.easeOutBack.transform(a.t.clamp(0.0, 1.0));
        _disc(canvas, _center(i), radius, _discColor(v), scale: s);
      } else if (flipping.contains(i)) {
        // Turn the disc over: squash across, swap colour at the midpoint.
        final t = a!.t.clamp(0.0, 1.0);
        final from = _discColor(oOther(a.mover));
        final to = _discColor(a.mover);
        _disc(canvas, _center(i), radius, t < 0.5 ? from : to,
            scaleX: math.cos(t * math.pi).abs());
      } else {
        _disc(canvas, _center(i), radius, _discColor(v));
      }
    }

    // Last-move marker (only when nothing is animating, so it lands once the
    // disc has settled).
    if (a == null && state.lastMove >= 0 && state.cells[state.lastMove] != oEmpty) {
      final ring = _discColor(oOther(state.cells[state.lastMove]));
      canvas.drawCircle(
        _center(state.lastMove),
        radius * 0.30,
        Paint()..color = ring.withValues(alpha: 0.65),
      );
    }
  }

  void _disc(
    Canvas canvas,
    Offset center,
    double radius,
    Color color, {
    double scale = 1,
    double scaleX = 1,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scaleX * scale, scale);
    canvas.drawCircle(Offset.zero, radius, Paint()..color = color);
    // A soft top-left highlight and a darker rim, derived from the disc colour.
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.4),
          radius: 0.95,
          colors: [
            _shift(color, 0.14).withValues(alpha: 0.85),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );
    // A firmer rim (darker than the disc) so a pale disc keeps a crisp
    // silhouette on the green felt rather than a soft, mushy edge.
    final rim = math.max(1.0, radius * 0.07);
    canvas.drawCircle(
      Offset.zero,
      radius - rim / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rim
        ..color = _shift(color, -0.26),
    );
    canvas.restore();
  }

  // The painter holds the live, mutated state, so a field diff would miss moves;
  // the board only rebuilds on a move or an animation tick.
  @override
  bool shouldRepaint(_OthelloPainter old) => true;
}
