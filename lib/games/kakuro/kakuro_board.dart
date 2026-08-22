import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'kakuro_module.dart';
import 'kakuro_solver.dart';

/// Erase button for the shell's per-game action slot, matching Sudoku's.
///
/// The pad has always had an erase key, and it is just as easy to miss here as
/// it was there. A wrong digit left in a run poisons every sum the player works
/// out from it, so removing one belongs in reach, not in the corner of a pad.
class KakuroEraseButton extends StatefulWidget {
  final GameSession session;

  const KakuroEraseButton({super.key, required this.session});

  @override
  State<KakuroEraseButton> createState() => _KakuroEraseButtonState();
}

class _KakuroEraseButtonState extends State<KakuroEraseButton> {
  KakuroState get _state => widget.session.boardState as KakuroState;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final enabled = _state.canEraseSelected && !widget.session.isComplete;
    return IconButton(
      key: const ValueKey('kakuro-erase'),
      tooltip: 'Erase',
      icon: Icon(
        Icons.backspace_outlined,
        color: enabled ? null : t.textDisabled,
      ),
      onPressed: enabled
          ? () {
              _state.eraseSelected();
              widget.session.markChanged();
            }
          : null,
    );
  }
}

class KakuroPencilToggle extends StatefulWidget {
  final GameSession session;

  const KakuroPencilToggle({super.key, required this.session});

  @override
  State<KakuroPencilToggle> createState() => _KakuroPencilToggleState();
}

class _KakuroPencilToggleState extends State<KakuroPencilToggle> {
  KakuroState get _state => widget.session.boardState as KakuroState;

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final on = _state.pencilMode;
    return IconButton(
      tooltip: on ? 'Pencil marks on' : 'Pencil marks off',
      isSelected: on,
      icon: Icon(on ? Icons.edit : Icons.edit_outlined,
          color: on ? t.accent : null),
      onPressed: () {
        setState(() => _state.pencilMode = !on);
        widget.session.markChanged();
      },
    );
  }
}

class KakuroBoard extends StatefulWidget {
  final KakuroModule module;
  final GameSession session;

  const KakuroBoard({super.key, required this.module, required this.session});

  @override
  State<KakuroBoard> createState() => _KakuroBoardState();
}

class _KakuroBoardState extends State<KakuroBoard> {
  final FocusNode _focus = FocusNode(debugLabel: 'kakuro-board');

  KakuroState get _state => widget.session.boardState as KakuroState;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    _focus.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  bool _setting(GameSetting s) =>
      widget.module.shell.settingValue<bool>(widget.module.id, s);

  void _select(int cell) {
    if (_state.black[cell]) return;
    setState(() => _state.selected = cell);
    widget.session.markChanged();
  }

  void _enter(int digit) {
    final cell = _state.selected;
    if (cell == null || widget.session.isComplete) return;
    if (_state.black[cell]) return;

    if (_state.pencilMode) {
      _state.pencil[cell] ^= KakuroSolver.bitOf(digit);
      widget.session.markChanged();
      return;
    }

    if (_state.values[cell] == digit) {
      _state.values[cell] = 0;
      widget.session.markChanged();
      return;
    }

    _state.values[cell] = digit;
    _state.pencil[cell] = 0;
    if (digit != _state.solution[cell]) widget.session.recordMistake();

    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  void _erase() {
    if (!_state.eraseSelected()) return;
    widget.session.markChanged();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final size = _state.size;
    final current = _state.selected ?? 0;

    int? step;
    if (key == LogicalKeyboardKey.arrowLeft) {
      step = -1;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      step = 1;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      step = -size;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      step = size;
    }
    if (step != null) {
      // Walk past walls to the next playable cell rather than stopping dead on
      // one, which is what makes keyboard play usable on a sparse grid.
      var next = current + step;
      while (next >= 0 && next < size * size) {
        if (!_state.black[next]) {
          _select(next);
          return KeyEventResult.handled;
        }
        next += step;
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      _erase();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space) {
      setState(() => _state.pencilMode = !_state.pencilMode);
      widget.session.markChanged();
      return KeyEventResult.handled;
    }
    for (var d = 1; d <= 9; d++) {
      if (key == LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + d) ||
          key == LogicalKeyboardKey(LogicalKeyboardKey.numpad0.keyId + d)) {
        _enter(d);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final size = _state.size;
    final selected = _state.selected;

    final runCells = <int>{};
    if (selected != null && _setting(KakuroModule.highlightRun)) {
      for (final run in KakuroModule.runsThrough(_state, selected)) {
        runCells.addAll(run.cells);
      }
    }

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side =
              (constraints.biggest.shortestSide - Space.md * 2).clamp(160.0, 620.0);
          final cell = side / size;
          // Scales up the entered digit (and the pad); the grid stays fitted to
          // the screen, and the digit sits in a FittedBox so it never overflows.
          final scale = tileScaleFor(widget.module.shell
              .settingValue<String>(widget.module.id, tileSizeSetting));

          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: side,
                height: side,
                child: Column(
                  children: [
                    for (var r = 0; r < size; r++)
                      Expanded(
                        child: Row(
                          // Stretch, or every cell is handed LOOSE height.
                          // A CustomPaint with no child and no explicit size
                          // collapses to zero in a loose axis, so the clue
                          // painter was drawing into a canvas 48 x 0: the
                          // diagonal came out as a flat hairline and both sums
                          // landed outside it. Kakuro without its sums is not
                          // a puzzle, and nothing failed — the cells were still
                          // there, still tappable, just blank.
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var c = 0; c < size; c++)
                              Expanded(
                                child: _KakuroCell(
                                  index: r * size + c,
                                  state: _state,
                                  tokens: t,
                                  cell: cell,
                                  scale: scale,
                                  selected: selected == r * size + c,
                                  inRun: runCells.contains(r * size + c),
                                  onTap: _select,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Space.md),
              _DigitPad(
                state: _state,
                tokens: t,
                allowed: selected == null
                    ? 0
                    : KakuroModule.candidatesFor(_state, selected),
                showTotals: _setting(KakuroModule.showRunTotals),
                onDigit: _enter,
                onErase: _erase,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KakuroCell extends StatelessWidget {
  final int index;
  final KakuroState state;
  final PuzzleTokens tokens;
  final double cell;
  final double scale;
  final bool selected;
  final bool inRun;
  final ValueChanged<int> onTap;

  const _KakuroCell({
    required this.index,
    required this.state,
    required this.tokens,
    required this.cell,
    required this.scale,
    required this.selected,
    required this.inRun,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isBlack = state.black[index];
    final right = state.rightSum[index];
    final down = state.downSum[index];

    if (isBlack) {
      return Container(
        decoration: BoxDecoration(
          // Wall fill. Identical to gridLineStrong in light; darker in dark so
          // the light clue sums drawn on it clear AA (measured 7.4:1 vs 4.27).
          color: tokens.clueWall,
          border: Border.all(color: tokens.gridLine, width: 0.5),
        ),
        child: (right > 0 || down > 0)
            ? CustomPaint(
                painter: _CluePainter(
                  right: right,
                  down: down,
                  // The clue sums ARE the puzzle, so they must clear AA on the
                  // wall. `surface` was white-on-grey in light and near-black
                  // on grey in dark — both ~3.3:1. `textPrimary` is the readable
                  // ink in either theme (dark on light, light on dark).
                  line: tokens.textPrimary,
                  text: tokens.textPrimary,
                  fontSize: cell * 0.32,
                ),
              )
            : null,
      );
    }

    final value = state.values[index];
    final wrong = value != 0 && value != state.solution[index];

    final Color background;
    if (selected) {
      background = tokens.accentMuted;
    } else if (inRun) {
      background = tokens.gridLine.withValues(alpha: 0.4);
    } else {
      background = tokens.cellEmpty;
    }

    return GestureDetector(
      key: ValueKey('kakuro-cell-$index'),
      onTap: () => onTap(index),
      child: Container(
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: tokens.gridLine, width: 0.5),
        ),
        child: Center(
          child: value != 0
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    style: Type.cellDigit.copyWith(
                      fontSize: cell * 0.55 * scale,
                      color: wrong ? tokens.error : tokens.accent,
                    ),
                  ),
                )
              : (state.pencil[index] != 0
                  ? _PencilGrid(
                      mask: state.pencil[index],
                      color: tokens.textSecondary,
                      cell: cell,
                    )
                  : null),
        ),
      ),
    );
  }
}

/// Draws the diagonal and the two sums on a clue square.
class _CluePainter extends CustomPainter {
  final int right;
  final int down;
  final Color line;
  final Color text;
  final double fontSize;

  _CluePainter({
    required this.right,
    required this.down,
    required this.line,
    required this.text,
    required this.fontSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, size.height),
      Paint()
        ..color = line.withValues(alpha: 0.55)
        ..strokeWidth = 1,
    );

    void label(String value, Offset at, Alignment align) {
      final painter = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            // A TextStyle built inside a painter inherits nothing from the
            // theme, so without this the sums render in the platform's default
            // face while every other number in the app is PuzzleSans — and the
            // tabular figures that keep two-digit sums aligned are lost.
            fontFamily: Type.family,
            color: text,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            fontFeatures: Type.tabular,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          at.dx - (align == Alignment.centerRight ? painter.width : 0),
          at.dy,
        ),
      );
    }

    if (right > 0) {
      label('$right', Offset(size.width - 2, 1), Alignment.centerRight);
    }
    if (down > 0) {
      label('$down', Offset(2, size.height - fontSize - 2), Alignment.centerLeft);
    }
  }

  @override
  bool shouldRepaint(_CluePainter old) =>
      old.right != right || old.down != down || old.fontSize != fontSize;
}

class _PencilGrid extends StatelessWidget {
  final int mask;
  final Color color;
  final double cell;

  const _PencilGrid({
    required this.mask,
    required this.color,
    required this.cell,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var col = 0; col < 3; col++)
                SizedBox(
                  width: cell / 3.4,
                  height: cell / 3.4,
                  child: Center(
                    child: mask & KakuroSolver.bitOf(row * 3 + col + 1) != 0
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${row * 3 + col + 1}',
                              style: Type.cellDigit.copyWith(
                                fontSize: 9,
                                color: color,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DigitPad extends StatelessWidget {
  final KakuroState state;
  final PuzzleTokens tokens;

  /// Digits the selected cell could still legally take, as a 9-bit mask.
  final int allowed;
  final bool showTotals;
  final ValueChanged<int> onDigit;
  final VoidCallback onErase;

  const _DigitPad({
    required this.state,
    required this.tokens,
    required this.allowed,
    required this.showTotals,
    required this.onDigit,
    required this.onErase,
  });

  @override
  Widget build(BuildContext context) {
    final selected = state.selected;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The row is reserved whenever totals are on, even with nothing
        // selected, so the first tap does not grow the pad and shift the
        // vertically-centred grid up under the player's finger.
        if (showTotals)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.sm),
            child: Text(
              selected != null ? _totals(selected) : ' ',
              style: TextStyle(fontSize: 12, color: tokens.textSecondary),
            ),
          ),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          alignment: WrapAlignment.center,
          children: [
            for (var d = 1; d <= 9; d++)
              _PadKey(
                key: ValueKey('kakuro-pad-$d'),
                label: '$d',
                tokens: tokens,
                // Greying out impossible digits is the single biggest quality
                // of life win in Kakuro; it is exactly the arithmetic the
                // player would otherwise redo in their head every cell.
                dimmed: selected != null &&
                    allowed & KakuroSolver.bitOf(d) == 0,
                onTap: () => onDigit(d),
              ),
            _PadKey(
              key: const ValueKey('kakuro-pad-erase'),
              label: 'Erase',
              icon: Icons.backspace_outlined,
              tokens: tokens,
              dimmed: false,
              onTap: onErase,
            ),
          ],
        ),
      ],
    );
  }

  String _totals(int cell) {
    final parts = <String>[];
    for (final run in KakuroModule.runsThrough(state, cell)) {
      var entered = 0;
      var blanks = 0;
      for (final c in run.cells) {
        if (state.values[c] == 0) {
          blanks++;
        } else {
          entered += state.values[c];
        }
      }
      parts.add('${run.sum} − $entered = ${run.sum - entered}'
          '${blanks > 0 ? ' in $blanks' : ''}');
    }
    return parts.join('     ');
  }
}

class _PadKey extends StatelessWidget {
  final String label;

  /// Drawn instead of [label] when set. The erase key used to be a bare '⌫'
  /// character, which renders as nothing in any face that lacks the glyph —
  /// and the app deliberately ships no font fallback, so on web that key was
  /// simply blank.
  final IconData? icon;
  final PuzzleTokens tokens;
  final bool dimmed;
  final VoidCallback onTap;

  const _PadKey({
    super.key,
    required this.label,
    this.icon,
    required this.tokens,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.surfaceRaised,
      borderRadius: Radii.smallAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.smallAll,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: Radii.smallAll,
            border: Border.all(color: tokens.gridLine),
          ),
          child: Center(
            child: icon != null
                ? Icon(
                    icon,
                    size: 20,
                    color: dimmed ? tokens.textDisabled : tokens.textPrimary,
                    semanticLabel: label,
                  )
                : Text(
                    label,
                    style: Type.cellDigit.copyWith(
                      fontSize: 17,
                      color: dimmed ? tokens.textDisabled : tokens.textPrimary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
