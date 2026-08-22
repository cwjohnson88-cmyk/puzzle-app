import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'nonogram_module.dart';

/// Fill / cross toggle for the shell's per-game action slot (§11.5).
class NonogramModeToggle extends StatefulWidget {
  final GameSession session;

  const NonogramModeToggle({super.key, required this.session});

  @override
  State<NonogramModeToggle> createState() => _NonogramModeToggleState();
}

class _NonogramModeToggleState extends State<NonogramModeToggle> {
  NonogramState get _state => widget.session.boardState as NonogramState;

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final crossing = _state.crossing;
    return IconButton(
      tooltip: crossing ? 'Marking crosses' : 'Filling squares',
      isSelected: crossing,
      icon: Icon(
        crossing ? Icons.close : Icons.square_rounded,
        color: crossing ? t.error : t.accent,
        size: crossing ? 22 : 18,
      ),
      onPressed: () {
        setState(() => _state.crossing = !crossing);
        widget.session.markChanged();
      },
    );
  }
}

class NonogramBoard extends StatefulWidget {
  final NonogramModule module;
  final GameSession session;

  const NonogramBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<NonogramBoard> createState() => _NonogramBoardState();
}

class _NonogramBoardState extends State<NonogramBoard> {
  /// What a drag is doing, decided by the first cell it touches. Without this,
  /// dragging across mixed cells toggles each one and undoes itself.
  Cell? _paintTarget;
  final Set<int> _painted = {};

  /// Painting is driven by raw pointer events on the grid rather than a pan
  /// recogniser.
  ///
  /// The grid sits inside two SingleChildScrollViews, and a scrollable wins the
  /// gesture arena against a child's pan every time — so the per-cell
  /// recognisers this used to rely on never fired, and dragging across five
  /// squares painted exactly one. A Listener sees pointer moves regardless of
  /// who wins the arena; suppressing scroll physics while a paint is in
  /// progress stops the two fighting.
  final GlobalKey _gridKey = GlobalKey();
  bool _painting = false;
  double _cellSize = 0;
  /// Gutter sizes in pixels, not in cells: clue numbers use a narrower unit
  /// than grid squares do.
  double _rowGutter = 0;
  double _colGutter = 0;

  /// Grid cell under a screen position, or null if the point is on a clue
  /// gutter or outside the grid.
  int? _cellAt(Offset global) {
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _cellSize <= 0) return null;
    final local = box.globalToLocal(global);
    final x = local.dx - _rowGutter;
    final y = local.dy - _colGutter;
    if (x < 0 || y < 0) return null;
    final c = (x / _cellSize).floor();
    final r = (y / _cellSize).floor();
    final size = _state.size;
    if (r < 0 || r >= size || c < 0 || c >= size) return null;
    return r * size + c;
  }

  void _beginPaint(Offset global) {
    final index = _cellAt(global);
    if (index == null) return;
    _paintTarget = _targetFor(index);
    _painted.clear();
    setState(() => _painting = true);
    _apply(index);
  }

  void _continuePaint(Offset global) {
    if (!_painting || _paintTarget == null) return;
    final index = _cellAt(global);
    if (index != null) _apply(index);
  }

  void _endPaint() {
    _paintTarget = null;
    _painted.clear();
    if (_painting) setState(() => _painting = false);
  }

  NonogramState get _state => widget.session.boardState as NonogramState;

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

  void _apply(int index) {
    if (widget.session.isComplete) return;
    if (_painted.contains(index)) return;
    _painted.add(index);

    final target = _paintTarget!;
    if (_state.marks[index] == target) return;

    _state.marks[index] = target;

    // A wrong fill is a real mistake; a cross never is, since crosses are the
    // player's own bookkeeping and cost nothing to be wrong about.
    if (target == Cell.filled && !_state.solution[index]) {
      widget.session.recordMistake();
    }

    if (_setting(NonogramModule.autoCross)) _autoCross(index);

    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  /// Once a line's filled squares are all placed, the rest of it can only be
  /// blanks — crossing them saves a lot of tedious tapping.
  void _autoCross(int index) {
    final size = _state.size;
    final r = index ~/ size;
    final c = index % size;

    var rowDone = true;
    for (var i = 0; i < size; i++) {
      final cell = r * size + i;
      if (_state.solution[cell] && _state.marks[cell] != Cell.filled) {
        rowDone = false;
        break;
      }
    }
    if (rowDone) {
      for (var i = 0; i < size; i++) {
        final cell = r * size + i;
        if (!_state.solution[cell] && _state.marks[cell] == Cell.unknown) {
          _state.marks[cell] = Cell.empty;
        }
      }
    }

    var colDone = true;
    for (var i = 0; i < size; i++) {
      final cell = i * size + c;
      if (_state.solution[cell] && _state.marks[cell] != Cell.filled) {
        colDone = false;
        break;
      }
    }
    if (colDone) {
      for (var i = 0; i < size; i++) {
        final cell = i * size + c;
        if (!_state.solution[cell] && _state.marks[cell] == Cell.unknown) {
          _state.marks[cell] = Cell.empty;
        }
      }
    }
  }

  Cell _targetFor(int index) {
    final current = _state.marks[index];
    final wanted = _state.crossing ? Cell.empty : Cell.filled;
    return current == wanted ? Cell.unknown : wanted;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final size = _state.size;

    final rowClueWidth = _maxClueLength(_state.rowClues);
    final colClueHeight = _maxClueLength(_state.colClues);

    return LayoutBuilder(
      builder: (context, constraints) {
        // The clue gutters scale with the grid, so a 20x20 does not squeeze the
        // playable area down to nothing on a phone.
        final totalCols = size + rowClueWidth;
        final totalRows = size + colClueHeight;
        final available = constraints.biggest.shortestSide - Space.md * 2;
        // The upper bound used to be 34, which had a 5x5 rendering at two
        // thirds the width it had room for and sitting in the middle of an
        // otherwise empty phone screen — small cells to tap for no reason. A
        // comfortable touch target is 48, so that is the floor of the ceiling;
        // large grids never reach it and are unaffected.
        // Same rule at both ends: never smaller than a finger can hit, never
        // bigger than it needs to be. A 20x20 fitted to a phone came out at
        // 13dp with clue numbers to match — the grid scrolls, so shrinking it
        // that far bought nothing and cost legibility.
        // The "Tile size" setting scales the whole grid (cells and clue
        // numbers) up; it already sits in a two-axis scroll view — with scroll
        // suppressed only while a paint is in progress — so a bigger board just
        // scrolls.
        final scale = tileScaleFor(widget.module.shell
            .settingValue<String>(widget.module.id, tileSizeSetting));
        final cell = (available /
                    (totalCols > totalRows ? totalCols : totalRows))
                .clamp(26.0, 56.0) *
            scale;

        // Clue numbers do not need a whole square each. At 20x20 the widest
        // row clue is eight numbers, which at a full cell was 208dp of a 375dp
        // screen — half the phone spent on the gutter, with six columns of
        // actual puzzle left beside it. A digit is much narrower than a square.
        // The numbers are sized off this unit rather than off the cell, so a
        // clue can never overflow its own slot whatever the face's metrics
        // are. Guessing the ratio the other way round overflowed twice.
        final clueUnit = cell * 0.72;

        _cellSize = cell;
        _rowGutter = clueUnit * rowClueWidth;
        _colGutter = clueUnit * colClueHeight;

        final physics = _painting
            ? const NeverScrollableScrollPhysics()
            : null;

        return Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: physics,
            child: SingleChildScrollView(
              physics: physics,
              child: Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Listener(
                  onPointerDown: (e) => _beginPaint(e.position),
                  onPointerMove: (e) => _continuePaint(e.position),
                  onPointerUp: (_) => _endPaint(),
                  onPointerCancel: (_) => _endPaint(),
                  child: KeyedSubtree(
                    key: _gridKey,
                    child: _buildTable(
                        t, cell, clueUnit, rowClueWidth, colClueHeight),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static int _maxClueLength(List<List<int>> clues) {
    var max = 1;
    for (final clue in clues) {
      if (clue.length > max) max = clue.length;
    }
    return max;
  }

  Widget _buildTable(
    PuzzleTokens t,
    double cell,
    double clueUnit,
    int rowClueWidth,
    int colClueHeight,
  ) {
    final size = _state.size;
    final dim = _setting(NonogramModule.dimCompletedClues);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
                width: clueUnit * rowClueWidth,
                height: clueUnit * colClueHeight),
            for (var c = 0; c < size; c++)
              _ColumnClue(
                clue: _state.colClues[c],
                cell: cell,
                unit: clueUnit,
                height: colClueHeight,
                tokens: t,
                done: dim && _state.isColComplete(c),
                heavyRight: (c + 1) % 5 == 0 && c != size - 1,
              ),
          ],
        ),
        for (var r = 0; r < size; r++)
          Row(
            children: [
              _RowClue(
                clue: _state.rowClues[r],
                cell: cell,
                unit: clueUnit,
                width: rowClueWidth,
                tokens: t,
                done: dim && _state.isRowComplete(r),
                heavyBottom: (r + 1) % 5 == 0 && r != size - 1,
              ),
              for (var c = 0; c < size; c++)
                _GridCell(
                  index: r * size + c,
                  mark: _state.marks[r * size + c],
                  wrong: _state.marks[r * size + c] == Cell.filled &&
                      !_state.solution[r * size + c],
                  cell: cell,
                  tokens: t,
                  heavyRight: (c + 1) % 5 == 0 && c != size - 1,
                  heavyBottom: (r + 1) % 5 == 0 && r != size - 1,
                ),
            ],
          ),
      ],
    );
  }
}

class _GridCell extends StatelessWidget {
  final int index;
  final Cell mark;

  /// A filled square that is not part of the picture.
  ///
  /// The shell counts one of these as a mistake, so the board has to show it —
  /// the same rule Sudoku learned the hard way. It matters more here than
  /// there: a nonogram is solved line by line from what is already on the
  /// grid, so one wrong square is not an isolated error, it is a false premise
  /// under every deduction that follows, and the player has no way to find it.
  final bool wrong;
  final double cell;
  final PuzzleTokens tokens;
  final bool heavyRight;
  final bool heavyBottom;

  const _GridCell({
    required this.index,
    required this.mark,
    required this.wrong,
    required this.cell,
    required this.tokens,
    required this.heavyRight,
    required this.heavyBottom,
  });

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey('nono-cell-$index'),
      child: Container(
        width: cell,
        height: cell,
        decoration: BoxDecoration(
          color: mark == Cell.filled
              ? (wrong ? tokens.error : tokens.cellFilled)
              : tokens.cellEmpty,
          border: Border(
            right: BorderSide(
              color: heavyRight ? tokens.gridLineStrong : tokens.gridLine,
              width: heavyRight ? 1.5 : 0.5,
            ),
            bottom: BorderSide(
              color: heavyBottom ? tokens.gridLineStrong : tokens.gridLine,
              width: heavyBottom ? 1.5 : 0.5,
            ),
            left: BorderSide(color: tokens.gridLine, width: 0.5),
            top: BorderSide(color: tokens.gridLine, width: 0.5),
          ),
        ),
        child: mark == Cell.empty
            ? Center(
                child: Icon(
                  Icons.close,
                  size: cell * 0.6,
                  color: tokens.textDisabled,
                ),
              )
            : null,
      ),
    );
  }
}

class _RowClue extends StatelessWidget {
  final List<int> clue;
  final double cell;

  /// Width of one clue number's slot. Narrower than a grid square.
  final double unit;
  final int width;
  final PuzzleTokens tokens;
  final bool done;
  final bool heavyBottom;

  const _RowClue({
    required this.clue,
    required this.cell,
    required this.unit,
    required this.width,
    required this.tokens,
    required this.done,
    required this.heavyBottom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: unit * width,
      height: cell,
      padding: const EdgeInsets.only(right: Space.xs),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: heavyBottom ? tokens.gridLineStrong : Colors.transparent,
            width: heavyBottom ? 1.5 : 0,
          ),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in clue)
              Padding(
                padding: const EdgeInsets.only(left: 3),
                child: Text(
                  '$n',
                  style: Type.cellDigit.copyWith(
                    fontSize: unit * 0.66,
                    color: done ? tokens.textDisabled : tokens.textPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ColumnClue extends StatelessWidget {
  final List<int> clue;
  final double cell;

  /// Height of one clue number's slot.
  final double unit;
  final int height;
  final PuzzleTokens tokens;
  final bool done;
  final bool heavyRight;

  const _ColumnClue({
    required this.clue,
    required this.cell,
    required this.unit,
    required this.height,
    required this.tokens,
    required this.done,
    required this.heavyRight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: cell,
      height: unit * height,
      padding: const EdgeInsets.only(bottom: Space.xs),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: heavyRight ? tokens.gridLineStrong : Colors.transparent,
            width: heavyRight ? 1.5 : 0,
          ),
        ),
      ),
      // Scaled to fit rather than sized to a ratio. Picking a font size as a
      // fraction of the slot and hoping it clears the face's line height
      // overflowed three separate times — at 0.62, at 0.72, and again by 1.1px
      // on a padded column. A FittedBox cannot be wrong about metrics.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final n in clue)
              Text(
                '$n',
                style: Type.cellDigit.copyWith(
                  fontSize: unit * 0.66,
                  color: done ? tokens.textDisabled : tokens.textPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
