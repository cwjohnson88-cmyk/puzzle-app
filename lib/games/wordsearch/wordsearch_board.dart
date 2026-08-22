import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'wordsearch_module.dart';

/// Drag across the letters to trace a word. The drag is locked to the eight
/// straight lines the generator uses, so a wobbly finger still selects a clean
/// run — the alternative is a game that feels broken on a phone.
class WordSearchBoard extends StatefulWidget {
  final WordSearchModule module;
  final GameSession session;

  const WordSearchBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<WordSearchBoard> createState() => _WordSearchBoardState();
}

class _WordSearchBoardState extends State<WordSearchBoard> {
  int? _anchor;

  WordSearchState get _state => widget.session.boardState as WordSearchState;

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

  bool _setting(GameSetting s) =>
      widget.module.shell.settingValue<bool>(widget.module.id, s);

  int? _cellAt(Offset local, double cellSize) {
    final col = (local.dx / cellSize).floor();
    final row = (local.dy / cellSize).floor();
    if (row < 0 || row >= _state.size || col < 0 || col >= _state.size) {
      return null;
    }
    return row * _state.size + col;
  }

  /// Snaps [target] onto whichever of the eight rays from [_anchor] it is
  /// closest to, and returns the cells along it.
  List<int> _lineFrom(int anchor, int target) {
    final size = _state.size;
    final ar = anchor ~/ size, ac = anchor % size;
    final tr = target ~/ size, tc = target % size;
    final dr = tr - ar, dc = tc - ac;
    if (dr == 0 && dc == 0) return [anchor];

    final absR = dr.abs(), absC = dc.abs();
    final int stepR, stepC, length;
    if (absR > absC * 2) {
      stepR = dr.sign;
      stepC = 0;
      length = absR;
    } else if (absC > absR * 2) {
      stepR = 0;
      stepC = dc.sign;
      length = absC;
    } else {
      stepR = dr.sign;
      stepC = dc.sign;
      length = absR > absC ? absR : absC;
    }

    final cells = <int>[];
    for (var i = 0; i <= length; i++) {
      final r = ar + stepR * i;
      final c = ac + stepC * i;
      if (r < 0 || r >= size || c < 0 || c >= size) break;
      cells.add(r * size + c);
    }
    return cells;
  }

  void _commit() {
    final selection = _state.selection;
    _state.selection = const [];
    _anchor = null;
    if (selection.length < 2) {
      setState(() {});
      return;
    }

    for (var i = 0; i < _state.placements.length; i++) {
      if (_state.found.contains(i)) continue;
      final cells = _state.placements[i].cells(_state.size);
      final matches = _sameCells(cells, selection) ||
          _sameCells(cells, selection.reversed.toList());
      if (matches) {
        _state.found.add(i);
        widget.session.markChanged();
        if (_state.isSolved) widget.session.markComplete();
        return;
      }
    }
    // A wrong drag costs nothing. Sweeping the grid to look is how the game is
    // played, so counting it as a mistake would punish playing properly.
    setState(() {});
  }

  static bool _sameCells(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > constraints.maxHeight * 1.2;
        final gridBox = wide
            ? constraints.maxHeight
            : constraints.maxWidth;
        final side = (gridBox - Space.md * 2).clamp(120.0, 720.0);
        final scale = tileScaleFor(widget.module.shell
            .settingValue<String>(widget.module.id, tileSizeSetting));

        final grid = _buildGrid(t, side, scale);
        final list = _WordList(
          state: _state,
          tokens: t,
          showLengths: _setting(WordSearchModule.showWordLengths),
        );

        return Padding(
          padding: const EdgeInsets.all(Space.md),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    grid,
                    const SizedBox(width: Space.lg),
                    Expanded(child: list),
                  ],
                )
              : Column(
                  children: [
                    grid,
                    const SizedBox(height: Space.md),
                    Expanded(child: list),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildGrid(PuzzleTokens t, double side, double scale) {
    final size = _state.size;
    final cellSize = side / size;
    final highlightFound = _setting(WordSearchModule.highlightFound);
    final foundCells = highlightFound ? _state.foundCells : <int>{};
    final selection = _state.selection.toSet();

    return SizedBox(
      width: side,
      height: side,
      // Raw pointer events, not a pan recogniser.
      //
      // onPanStart reports where the drag was RECOGNISED — after roughly
      // eighteen logical pixels of movement — not where the finger went down.
      // Anchoring on that dropped the first letter of the word: a trace of a
      // six-cell word arrived as five cells and matched nothing. On the 18x18
      // Expert grid, where cells are small, it would have missed almost every
      // time. A Listener sees the actual touch-down.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          final cell = _cellAt(e.localPosition, cellSize);
          if (cell == null) return;
          _anchor = cell;
          setState(() => _state.selection = [cell]);
        },
        onPointerMove: (e) {
          final anchor = _anchor;
          if (anchor == null) return;
          final cell = _cellAt(e.localPosition, cellSize);
          if (cell == null) return;
          setState(() => _state.selection = _lineFrom(anchor, cell));
        },
        onPointerUp: (_) => _commit(),
        onPointerCancel: (_) => _commit(),
        child: Container(
          decoration: BoxDecoration(
            color: t.board,
            border: Border.all(color: t.gridLineStrong, width: 2),
          ),
          // A ring around each found word, drawn over the letters — which is
          // how a word search is marked on paper, and what a pale cell wash
          // never quite reads as.
          foregroundDecoration: highlightFound
              ? _FoundRings(
                  placements: [
                    for (final i in _state.found) _state.placements[i],
                  ],
                  size: size,
                  color: t.accent,
                )
              : null,
          child: Column(
            children: [
              for (var r = 0; r < size; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (var c = 0; c < size; c++)
                        Expanded(
                          child: _LetterCell(
                            key: ValueKey('ws-cell-${r * size + c}'),
                            letter: _state.grid[r * size + c],
                            tokens: t,
                            scale: scale,
                            selected: selection.contains(r * size + c),
                            found: foundCells.contains(r * size + c),
                            hinted: _state.hinted.contains(r * size + c),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LetterCell extends StatelessWidget {
  final String letter;
  final PuzzleTokens tokens;
  final double scale;
  final bool selected;
  final bool found;
  final bool hinted;

  const _LetterCell({
    super.key,
    required this.letter,
    required this.tokens,
    required this.scale,
    required this.selected,
    required this.found,
    required this.hinted,
  });

  @override
  Widget build(BuildContext context) {
    final Color background;
    if (selected) {
      background = tokens.accent;
    } else if (found) {
      background = tokens.accentMuted;
    } else if (hinted) {
      background = tokens.success.withValues(alpha: 0.22);
    } else {
      background = tokens.cellEmpty;
    }

    return Container(
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: tokens.gridLine, width: 0.5),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Text(
              letter.toUpperCase(),
              style: Type.cellDigit.copyWith(
                fontSize: 18 * scale,
                color: selected ? tokens.surface : tokens.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WordList extends StatelessWidget {
  final WordSearchState state;
  final PuzzleTokens tokens;
  final bool showLengths;

  const _WordList({
    required this.state,
    required this.tokens,
    required this.showLengths,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Wrap(
        spacing: Space.md,
        runSpacing: Space.sm,
        children: [
          for (var i = 0; i < state.placements.length; i++)
            Builder(builder: (context) {
              final found = state.found.contains(i);
              final word = state.placements[i].word;
              return Text(
                showLengths ? '$word (${word.length})' : word,
                style: TextStyle(
                  fontSize: 14,
                  color: found ? tokens.textDisabled : tokens.textPrimary,
                  decoration: found ? TextDecoration.lineThrough : null,
                  decorationColor: tokens.textDisabled,
                ),
              );
            }),
        ],
      ),
    );
  }
}


/// Rings every found word, as a pencil would.
///
/// A [Decoration] rather than a painter widget so it can sit in the grid's own
/// `foregroundDecoration` and draw over the letters without another layer in
/// the tree. The capsule follows the word's direction, so diagonals get a
/// slanted ring rather than a box.
class _FoundRings extends Decoration {
  final List<Placement> placements;
  final int size;
  final Color color;

  const _FoundRings({
    required this.placements,
    required this.size,
    required this.color,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _FoundRingsPainter(this);
}

class _FoundRingsPainter extends BoxPainter {
  final _FoundRings spec;

  _FoundRingsPainter(this.spec);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final box = cfg.size;
    if (box == null || box.isEmpty || spec.size == 0) return;
    final cell = box.width / spec.size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, cell * 0.09)
      ..color = spec.color.withValues(alpha: 0.85);

    for (final p in spec.placements) {
      final cells = p.cells(spec.size);
      if (cells.isEmpty) continue;
      Offset centreOf(int index) => offset +
          Offset(
            (index % spec.size + 0.5) * cell,
            (index ~/ spec.size + 0.5) * cell,
          );

      final start = centreOf(cells.first);
      final end = centreOf(cells.last);
      final mid = (start + end) / 2;
      final along = (end - start).distance + cell * 0.82;

      canvas.save();
      canvas.translate(mid.dx, mid.dy);
      canvas.rotate(math.atan2(end.dy - start.dy, end.dx - start.dx));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: along,
            height: cell * 0.82,
          ),
          Radius.circular(cell * 0.41),
        ),
        paint,
      );
      canvas.restore();
    }
  }
}
