import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'sudoku_module.dart';
import 'sudoku_solver.dart';

/// Pencil-mode toggle for the shell's per-game action slot (§11.5).
class SudokuPencilToggle extends StatefulWidget {
  final GameSession session;

  const SudokuPencilToggle({super.key, required this.session});

  @override
  State<SudokuPencilToggle> createState() => _SudokuPencilToggleState();
}

class _SudokuPencilToggleState extends State<SudokuPencilToggle> {
  SudokuState get _state => widget.session.boardState as SudokuState;

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final on = _state.pencilMode;
    return IconButton(
      tooltip: on ? 'Pencil marks on' : 'Pencil marks off',
      isSelected: on,
      icon: Icon(
        on ? Icons.edit : Icons.edit_outlined,
        color: on ? t.accent : null,
      ),
      onPressed: () {
        setState(() => _state.pencilMode = !on);
        widget.session.markChanged();
      },
    );
  }
}

/// Erase button for the shell's per-game action slot (§11.5).
///
/// The number pad has always carried a backspace key, but it is the tenth key
/// in a grid of ten and players do not find it. A wrong entry left on the board
/// silently corrupts every deduction that follows it, so getting rid of one has
/// to be the easiest thing on the screen, not the best hidden.
class SudokuEraseButton extends StatefulWidget {
  final GameSession session;

  const SudokuEraseButton({super.key, required this.session});

  @override
  State<SudokuEraseButton> createState() => _SudokuEraseButtonState();
}

class _SudokuEraseButtonState extends State<SudokuEraseButton> {
  SudokuState get _state => widget.session.boardState as SudokuState;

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
      key: const ValueKey('sudoku-erase'),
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

/// Undo button for the shell's per-game action slot (§11.5).
class SudokuUndoButton extends StatefulWidget {
  final GameSession session;

  const SudokuUndoButton({super.key, required this.session});

  @override
  State<SudokuUndoButton> createState() => _SudokuUndoButtonState();
}

class _SudokuUndoButtonState extends State<SudokuUndoButton> {
  SudokuState get _state => widget.session.boardState as SudokuState;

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
    final enabled = _state.canUndo && !widget.session.isComplete;
    return IconButton(
      key: const ValueKey('sudoku-undo'),
      tooltip: 'Undo',
      icon: Icon(
        Icons.undo,
        color: enabled ? null : t.textDisabled,
      ),
      onPressed: enabled
          ? () {
              _state.undo();
              widget.session.markChanged();
            }
          : null,
    );
  }
}

/// [c] at [factor] of its own alpha.
///
/// Scaling a token's own alpha rather than writing a new one keeps the
/// light/dark relationship intact: `accentMuted` is 0.14 in light and 0.20 in
/// dark for contrast reasons, and a fixed replacement alpha would throw that
/// away. Every wash below stays inside §2.5's quiet band (1.0-1.35:1 on the
/// board) in both themes.
Color _fade(Color c, double factor) => c.withValues(alpha: c.a * factor);

class SudokuBoard extends StatefulWidget {
  final SudokuModule module;
  final GameSession session;

  const SudokuBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<SudokuBoard> createState() => _SudokuBoardState();
}

class _SudokuBoardState extends State<SudokuBoard> {
  final FocusNode _focus = FocusNode(debugLabel: 'sudoku-board');

  /// Which cell the last digit landed in, and a counter that changes on every
  /// entry so the same cell can settle twice in a row (§4.30). `_settleCell`
  /// is -1 when nothing is owed an animation.
  int _settleCell = -1;
  int _settleToken = 0;
  bool _settleCorrect = false;

  SudokuState get _state => widget.session.boardState as SudokuState;
  SudokuModule get _module => widget.module;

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
      _module.shell.settingValue<bool>(_module.id, s);

  // ------------------------------------------------------------------ input

  void _select(int cell) {
    setState(() => _state.selected = cell);
    widget.session.markChanged();
  }

  void _enter(int digit) {
    final cell = _state.selected;
    if (cell == null || widget.session.isComplete) return;
    if (_state.isGiven(cell)) return;

    if (_state.pencilMode) {
      _state.remember(cell);
      _state.pencil[cell] ^= bitOf(digit);
      widget.session.markChanged();
      return;
    }

    // Re-entering the same digit clears it, which is what every Sudoku app
    // does and what players reach for first.
    if (_state.values[cell] == digit) {
      _state.remember(cell);
      _state.values[cell] = 0;
      _clearSettle();
      widget.session.markChanged();
      return;
    }

    _state.remember(cell);
    _state.values[cell] = digit;
    _state.pencil[cell] = 0;

    // A correct digit LANDS: it squash-settles into the cell and the entry
    // reads as having weight. A wrong one does not — it simply stains the cell
    // red (§4.30, §4.32). That difference is the whole of the feedback; the
    // board never blocks, reverts, shakes or nags.
    _settleCell = cell;
    _settleToken++;
    _settleCorrect = digit == _state.solution[cell];

    if (digit != _state.solution[cell]) {
      // Counting a wrong digit as a mistake is what makes the star thresholds
      // in §5 mean anything.
      widget.session.recordMistake();
    } else if (_setting(SudokuModule.autoRemoveCandidates)) {
      final bit = bitOf(digit);
      for (final p in peers[cell]) {
        _state.pencil[p] &= ~bit;
      }
    }

    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  /// Forgets any owed settle animation, so a digit that arrives by undo or
  /// leaves by erase never replays the landing of a digit the player typed.
  void _clearSettle() {
    _settleCell = -1;
    _settleCorrect = false;
  }

  void _erase() {
    if (!_state.eraseSelected()) return;
    _clearSettle();
    widget.session.markChanged();
  }

  /// §14 asked for desktop grid navigation to be specced before Sudoku was
  /// built, precisely because retrofitting it is painful. Arrows move, digits
  /// enter, backspace clears, space toggles pencil mode.
  void _undo() {
    if (_state.undo() == null) return;
    _clearSettle();
    widget.session.markChanged();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final current = _state.selected ?? 0;

    final control = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (control && key == LogicalKeyboardKey.keyZ) {
      _undo();
      return KeyEventResult.handled;
    }

    int? move;
    if (key == LogicalKeyboardKey.arrowLeft) {
      move = current % 9 == 0 ? current + 8 : current - 1;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      move = current % 9 == 8 ? current - 8 : current + 1;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      move = current < 9 ? current + 72 : current - 9;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      move = current >= 72 ? current - 72 : current + 9;
    }
    if (move != null) {
      _select(move);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0) {
      _erase();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.space) {
      setState(() => _state.pencilMode = !_state.pencilMode);
      widget.session.markChanged();
      return KeyEventResult.handled;
    }

    for (var d = 1; d <= 9; d++) {
      final digit = LogicalKeyboardKey(
        LogicalKeyboardKey.digit0.keyId + d,
      );
      final numpad = LogicalKeyboardKey(
        LogicalKeyboardKey.numpad0.keyId + d,
      );
      if (key == digit || key == numpad) {
        _enter(d);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  // ------------------------------------------------------------------ render

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    // §3.5: under reduce motion nothing animates and everything is drawn at its
    // end state, so a reduce-motion screenshot is identical to a settled one.
    final reduced = Motion.reduced(context);
    final conflicts = _setting(SudokuModule.highlightDuplicates)
        ? _state.conflicts()
        : const <int>{};

    final selected = _state.selected;
    final selectedDigit =
        selected == null ? 0 : _state.values[selected];

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > constraints.maxHeight * 1.25;
          final grid = _Grid(
            state: _state,
            tokens: t,
            conflicts: conflicts,
            selected: selected,
            selectedDigit:
                _setting(SudokuModule.highlightSameDigit) ? selectedDigit : 0,
            showPencil: _setting(SudokuModule.showPencilMarks),
            settleCell: _settleCell,
            settleToken: _settleToken,
            settleEnabled: _settleCorrect && !reduced,
            reduced: reduced,
            onTap: _select,
          );
          final pad = _NumberPad(
            state: _state,
            tokens: t,
            vertical: wide,
            reduced: reduced,
            onDigit: _enter,
            onErase: _erase,
          );

          if (wide) {
            // Landscape/desktop: the same colour block, stood on its end
            // against the right edge. One region holds every control in both
            // orientations, so the game does not look like two apps.
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.md),
                    child: Center(child: grid),
                  ),
                ),
                _ControlSlab(child: Center(child: pad)),
              ],
            );
          }

          // Phone: the board takes the top of the screen with nothing above it,
          // and every control colour-blocks into ONE slab that begins the
          // instant the board ends and runs to the bottom edge (§4.39).
          //
          // This layout used to give the grid whatever it wanted and hand the
          // remainder to a `SizedBox` — which on a 375x812 screen left about
          // 215 logical pixels, a quarter of the phone, as blank scaffold
          // between the puzzle and the thing you type into it. No reference
          // board wastes a band like that: in good-sudoku/00.png the saturated
          // slab starts at the board's last row and fills the bottom third.
          //
          // The grid still gets NO side padding — good-sudoku's board runs edge
          // to edge, and at 375 width that is 32 more logical pixels of board,
          // which is 32 more pixels of digit.
          final boardSide = math.max(
            0.0,
            math.min(
              constraints.maxWidth,
              math.min(
                constraints.maxHeight * _boardShareOfHeight,
                constraints.maxHeight - _slabFloor,
              ),
            ),
          );
          return Column(
            children: [
              SizedBox(
                width: constraints.maxWidth,
                height: boardSide,
                child: Center(child: grid),
              ),
              Expanded(child: _ControlSlab(child: pad)),
            ],
          );
        },
      ),
    );
  }
}

/// The board never takes more than this fraction of the height available to it,
/// so the control slab is never squeezed into a sliver on an unusual aspect
/// ratio. Measured off good-sudoku/00.png, where the board is 57% of the screen
/// below the store banner and the yellow slab is the other 43%.
const double _boardShareOfHeight = 0.60;

/// And the slab never gets less than this, whatever the board would like. Three
/// rows of keys plus an erase bar plus their gutters need 224 logical pixels
/// before a key drops under §4.35's 44 dp target, and the slab's own padding is
/// on top of that.
const double _slabFloor = 260;

/// The one region every control lives in (§4.39).
///
/// Flat, edge to edge, and Sudoku's own identity field from §2.2 — the same
/// colour in light and dark on purpose, because a flat field is not text and
/// the game should be nameable from its colour with every label covered. It is
/// the single most confident colour in the reference library and it belongs to
/// this game.
///
/// The gold runs behind the gesture bar; the keys inside it do not.
class _ControlSlab extends StatelessWidget {
  final Widget child;

  const _ControlSlab({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: GameIdentities.sudoku.field,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: child,
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  final SudokuState state;
  final PuzzleTokens tokens;
  final Set<int> conflicts;
  final int? selected;
  final int selectedDigit;
  final bool showPencil;
  final int settleCell;
  final int settleToken;
  final bool settleEnabled;
  final bool reduced;
  final ValueChanged<int> onTap;

  const _Grid({
    required this.state,
    required this.tokens,
    required this.conflicts,
    required this.selected,
    required this.selectedDigit,
    required this.showPencil,
    required this.settleCell,
    required this.settleToken,
    required this.settleEnabled,
    required this.reduced,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Type is sized from the cell, not from a hardcoded point size: §4.34
          // wants the primary glyph at ~60% of its cell, and a board that is
          // 375 wide on a phone and 900 on a desktop cannot honour that with
          // one number.
          final side = constraints.biggest.shortestSide / 9;

          return CustomPaint(
            // Lines paint OVER the cells, so a wash runs the full width of its
            // cell and the structure sits on top of it — the same order the
            // reference boards draw in. A foreground painter never hit-tests,
            // so taps still reach the cells beneath.
            foregroundPainter: _GridLines(
              hairline: tokens.gridLine,
              rule: tokens.gridLineStrong,
            ),
            child: Container(
              color: tokens.board,
              child: Column(
                children: [
                  for (var r = 0; r < 9; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < 9; c++)
                            Expanded(
                              child: _Cell(
                                index: r * 9 + c,
                                side: side,
                                state: state,
                                tokens: tokens,
                                conflicts: conflicts,
                                selected: selected,
                                selectedDigit: selectedDigit,
                                showPencil: showPencil,
                                settleToken:
                                    r * 9 + c == settleCell ? settleToken : 0,
                                settleEnabled: settleEnabled,
                                reduced: reduced,
                                onTap: onTap,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Three line weights, so a player learns the ruleset from the drawing without
/// being told (§4.33): the outer boundary is heaviest, the 3x3 rules next, and
/// the cosmetic cell dividers are hairlines. Structure is drawn heavier than
/// content, and only two colours are spent on all three.
class _GridLines extends CustomPainter {
  final Color hairline;
  final Color rule;

  const _GridLines({required this.hairline, required this.rule});

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 9;

    // Antialiasing off: an axis-aligned 1px rule that lands on a half pixel
    // blurs into a 2px grey smear, and a board is nothing but axis-aligned
    // rules.
    final thin = Paint()
      ..color = hairline
      ..strokeWidth = Strokes.hairline
      ..isAntiAlias = false;
    final heavy = Paint()
      ..color = rule
      ..strokeWidth = Strokes.rule
      ..isAntiAlias = false;

    for (var i = 1; i < 9; i++) {
      final at = i * cell;
      final paint = i % 3 == 0 ? heavy : thin;
      canvas.drawLine(Offset(at, 0), Offset(at, size.height), paint);
      canvas.drawLine(Offset(0, at), Offset(size.width, at), paint);
    }

    // Inset by half the stroke so the frame is not clipped in half by the
    // edge of the board — the phone layout runs the grid to the screen edge.
    const inset = Strokes.boundary / 2;
    canvas.drawRect(
      Rect.fromLTWH(
        inset,
        inset,
        size.width - Strokes.boundary,
        size.height - Strokes.boundary,
      ),
      Paint()
        ..color = rule
        ..strokeWidth = Strokes.boundary
        ..style = PaintingStyle.stroke
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_GridLines old) =>
      old.hairline != hairline || old.rule != rule;
}

class _Cell extends StatefulWidget {
  final int index;

  /// Logical size of one cell, which every glyph on the board is measured from.
  final double side;
  final SudokuState state;
  final PuzzleTokens tokens;
  final Set<int> conflicts;
  final int? selected;
  final int selectedDigit;
  final bool showPencil;
  final int settleToken;
  final bool settleEnabled;
  final bool reduced;
  final ValueChanged<int> onTap;

  const _Cell({
    required this.index,
    required this.side,
    required this.state,
    required this.tokens,
    required this.conflicts,
    required this.selected,
    required this.selectedDigit,
    required this.showPencil,
    required this.settleToken,
    required this.settleEnabled,
    required this.reduced,
    required this.onTap,
  });

  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  bool _pressed = false;

  /// True while a press-down or press-up fill change is in flight. A press
  /// resolves in 90 ms in BOTH directions (§4.29); a selection moving cell to
  /// cell takes the longer traverse. One AnimatedContainer serves both, so it
  /// has to be told which transition it is running.
  bool _pressing = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() {
      _pressed = value;
      _pressing = true;
    });
  }

  static int _box(int i) => (i ~/ 27) * 3 + (i % 9) ~/ 3;

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final state = widget.state;
    final index = widget.index;
    final r = index ~/ 9;
    final c = index % 9;
    final value = state.values[index];
    final given = state.isGiven(index);
    final selected = widget.selected;
    final isSelected = selected == index;
    final inScope = selected != null &&
        !isSelected &&
        (selected ~/ 9 == r ||
            selected % 9 == c ||
            _box(selected) == _box(index));
    final sameDigit = widget.selectedDigit != 0 &&
        value == widget.selectedDigit &&
        !isSelected;

    // A wrong digit usually does NOT duplicate anything in its row, column or
    // box, so the duplicate highlight alone left most mistakes looking exactly
    // like correct answers — while still silently costing the player a star.
    // If the shell is going to count it, the board has to show it.
    final isWrong = !given && value != 0 && value != state.solution[index];

    // Four tiers, and every one of them is a whisper except the selected cell:
    // §2.5's bimodal rule says board state sits at 1.0-1.35:1 and content at
    // 12-21:1, with nothing in between. Ordered loudest first.
    final Color background;
    if (isSelected) {
      background = t.accentMuted;
    } else if (_pressed) {
      background = t.pressWash;
    } else if (isWrong) {
      // A duplicate of a wrong digit gets the stronger stain; a lone wrong
      // digit still gets one, because that is the common case and it used to
      // look exactly like a correct answer.
      background = widget.conflicts.contains(index)
          ? _fade(t.error, 0.16)
          : _fade(t.error, 0.08);
    } else if (sameDigit) {
      // Every other copy of the digit you are holding: accent-hued like the
      // selection, one step quieter (~1.17:1 light), so the three tiers read as
      // one hue at three intensities the way sudoku-com/01.png does, and the
      // neutral peer wash below stays a separate idea in a separate hue.
      background = _fade(t.accentMuted, 0.75);
    } else if (inScope) {
      background = t.peerWash;
    } else {
      background = t.cellEmpty;
    }

    // The second half of two-tier selection (§4.27). The peers get a wash; the
    // active cell gets the wash AND a ring in the accent itself, so it is
    // unmistakable from across the room without a mid-contrast fill that would
    // fight the digit sitting on it. Drawn as a foreground decoration, so it
    // costs the cell's content no space and nothing reflows when it appears.
    final ring = isSelected ? t.accent : _fade(t.accent, 0);

    // Red means one thing and one thing only: THIS digit is wrong.
    //
    // It used to also mean "this digit duplicates another in its row, column
    // or box", and those are not the same claim. A correct digit can only ever
    // clash with a WRONG one — two correct digits cannot duplicate each other —
    // so every cell the duplicate check reddened without this test was
    // innocent. Put the right digit in the right square while a stray copy of
    // it sat in the same row, and the board called them both wrong. That
    // reads, correctly, as the game not knowing its own answer, and it poisons
    // everything the player deduces next.
    final Color textColor;
    if (given) {
      textColor = t.textPrimary;
    } else if (isWrong) {
      textColor = t.error;
    } else {
      textColor = t.accent;
    }

    // Weight carries the same information as colour, redundantly (§5.4). A
    // given is the heaviest thing in its cell because it is structure, and a
    // wrong entry is heavy because red must never be the only channel saying
    // so — a player who cannot separate red from black still sees a digit that
    // is drawn differently from every correct one around it.
    final weight = given || isWrong ? FontWeight.w700 : FontWeight.w500;

    Widget? content;
    if (value != 0) {
      content = Text(
        '$value',
        textAlign: TextAlign.center,
        style: Type.cellDigit.copyWith(
          // §4.34: the primary glyph occupies ~60% of its cell height. A
          // figure is about 0.72 em tall in a grotesque, so the point size is
          // the glyph height divided by that — measured, not guessed, and it
          // scales with the board instead of being pinned at 24.
          fontSize: widget.side * Type.glyphOfCell / _figureOfEm,
          height: 1,
          fontWeight: weight,
          color: textColor,
        ),
      );
      if (widget.settleToken != 0 && widget.settleEnabled) {
        content = _SettleDigit(token: widget.settleToken, child: content);
      }
    } else if (widget.showPencil && state.pencil[index] != 0) {
      content = _PencilMarks(
        mask: state.pencil[index],
        side: widget.side,
        color: t.textSecondary,
      );
    }

    return GestureDetector(
      key: ValueKey('sudoku-cell-$index'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () => widget.onTap(index),
      child: AnimatedContainer(
        // Selection and peer highlight EASE from cell to cell rather than
        // cutting (§3.1 traverse); the press state is a fill change only, with
        // no scale, no elevation and no ripple (§4.29), so it runs at the
        // shorter press duration.
        duration: widget.reduced
            ? Duration.zero
            : (_pressing ? Motion.press : Motion.traverse),
        curve: Motion.standard,
        onEnd: () {
          // Never setState from here under reduce motion: a zero-duration
          // implicit animation completes synchronously inside
          // didUpdateWidget — i.e. during a build — and setState there is an
          // error. Nothing is animating in that case anyway.
          if (!_pressing || widget.reduced || !mounted) return;
          setState(() => _pressing = false);
        },
        decoration: BoxDecoration(color: background),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: ring, width: Strokes.rule),
        ),
        alignment: Alignment.center,
        child: content,
      ),
    );
  }
}

/// Height of a figure as a fraction of the em box, for a grotesque with lining
/// numerals. Used to turn "the glyph should be 60% of the cell" into a point
/// size. If [Type.family] is ever set to a face with unusually short numerals,
/// this is the one number to re-measure.
const double _figureOfEm = 0.72;

/// The correct-entry squash-settle (§4.30): scaleY 1.18 -> 0.94 -> 1.0 over
/// 160 ms. No colour flash, no particle, no sound, and no scale on the cell
/// itself — only the digit moves, so nothing on the board reflows (§4.31).
///
/// Only ever mounted on the one cell a digit just landed in, and never under
/// reduce motion, so the board is not carrying 81 idle controllers.
class _SettleDigit extends StatefulWidget {
  final int token;
  final Widget child;

  const _SettleDigit({required this.token, required this.child});

  @override
  State<_SettleDigit> createState() => _SettleDigitState();
}

class _SettleDigitState extends State<_SettleDigit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.settle,
  );

  late final Animation<double> _scaleY = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(begin: Motion.squashPeak, end: Motion.squashDip)
          .chain(CurveTween(curve: Motion.settleC)),
      weight: 45.0,
    ),
    TweenSequenceItem(
      tween: Tween<double>(begin: Motion.squashDip, end: 1.0)
          .chain(CurveTween(curve: Motion.settleC)),
      weight: 55.0,
    ),
  ]).animate(_controller);

  @override
  void initState() {
    super.initState();
    _controller.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant _SettleDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The same cell can take a second digit without the widget ever leaving
    // the tree, so the token — not the mount — is what fires the animation.
    if (widget.token != oldWidget.token) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleY,
      child: widget.child,
      builder: (context, child) => Transform.scale(
        scaleY: _scaleY.value,
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _PencilMarks extends StatelessWidget {
  final int mask;
  final double side;
  final Color color;

  const _PencilMarks({
    required this.mask,
    required this.side,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    // A candidate is a 3x3 subdivision of the cell, so its own type is sized
    // from the third, not from the whole. §4.34's 20%-of-the-primary-glyph
    // figure is for a provenance ghost in a corner; nine of those in a grid
    // would be five logical pixels tall and unreadable.
    //
    // Divided by 3.2 rather than 3 so the block sits inside the cell with a
    // hair of margin and can never overflow it by a rounding error.
    final box = side / 3.2;
    final fontSize = box * 0.72;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var row = 0; row < 3; row++)
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var col = 0; col < 3; col++)
                SizedBox(
                  width: box,
                  height: box,
                  child: Center(
                    child: mask & bitOf(row * 3 + col + 1) != 0
                        ? Text(
                            '${row * 3 + col + 1}',
                            textAlign: TextAlign.center,
                            style: Type.cellDigit.copyWith(
                              fontSize: fontSize,
                              height: 1,
                              fontWeight: FontWeight.w400,
                              color: color,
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

class _NumberPad extends StatelessWidget {
  final SudokuState state;
  final PuzzleTokens tokens;
  final bool vertical;
  final bool reduced;
  final ValueChanged<int> onDigit;
  final VoidCallback onErase;

  const _NumberPad({
    required this.state,
    required this.tokens,
    required this.vertical,
    required this.reduced,
    required this.onDigit,
    required this.onErase,
  });

  /// How many of each digit are still genuinely missing.
  ///
  /// Counted against the solution, not against whatever is on the board. If a
  /// wrong copy of a digit counted toward its total, placing one could take the
  /// tally to nine and grey the key out while a real home for that digit was
  /// still empty — locking the player out of the digit they needed, for a
  /// reason nothing on screen explained.
  int _remaining(int digit) {
    var placed = 0;
    for (var i = 0; i < 81; i++) {
      if (state.values[i] == digit && state.solution[i] == digit) placed++;
    }
    return 9 - placed;
  }

  @override
  Widget build(BuildContext context) {
    final digits = <Widget>[
      // A digit with all nine placed leaves the pad entirely rather than
      // greying out. Its slot stays empty: the keys must not shuffle under a
      // thumb that already knows where they are.
      for (var d = 1; d <= 9; d++)
        if (_remaining(d) > 0)
          _PadButton(
            key: ValueKey('sudoku-pad-$d'),
            label: '$d',
            tokens: tokens,
            badge: '${_remaining(d)}',
            reduced: reduced,
            onTap: () => onDigit(d),
          )
        else
          // Keyed per digit: nine finished digits meant nine identical keys,
          // and a lazy grid cannot tell those siblings apart.
          SizedBox.shrink(key: ValueKey('sudoku-pad-done-$d')),
    ];

    final erase = _PadButton(
      key: const ValueKey('sudoku-pad-erase'),
      // The mark this key makes is the removal of a digit, and the shell's
      // erase button already draws that with this glyph (§4.37) — one icon
      // for one action, in one family. It used to be a bare '⌫' character,
      // which renders as an empty tofu box in any face that lacks it.
      icon: Icons.backspace_outlined,
      tokens: tokens,
      badge: null,
      reduced: reduced,
      onTap: onErase,
    );

    if (vertical) {
      // Landscape: the same 3x3 block and the same bar under it, at a fixed
      // key size, because the slab beside a landscape board has height to
      // spare and no reason to stretch.
      const keySide = 56.0;
      return SizedBox(
        width: keySide * 3 + _padGutter * 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: keySide * 3 + _padGutter * 2,
              child: GridView.count(
                crossAxisCount: 3,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: _padGutter,
                crossAxisSpacing: _padGutter,
                children: digits,
              ),
            ),
            const SizedBox(height: _padGutter),
            SizedBox(height: Space.touchTarget, child: erase),
          ],
        ),
      );
    }

    // Three columns, not five: the pad is a Sudoku box, which is the shape
    // good-sudoku/00.png reaches for too, and it is the only arrangement that
    // fills a slab this tall with keys instead of air. Five columns on a 375
    // phone left 62 dp of key width and no way to spend the height.
    //
    // Erase gets the full width beneath the block rather than sitting as the
    // tenth key of ten, which is exactly where players failed to find it.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Size is computed, not guessed. A fixed 116 clipped the bottom row of
        // keys on a 360 dp phone; a fixed anything is wrong when the slab is
        // whatever the board did not take.
        final widthLimit = (constraints.maxWidth - _padGutter * 2) / 3;
        // Height budget: three key rows, two gutters between them, one gutter
        // above the erase bar, and the bar itself.
        const gutters = _padGutter * 3;
        const budget = 3 + _eraseOfKey;
        var keyHeight = math.min(
          widthLimit / _padAspect,
          (constraints.maxHeight - gutters) / budget,
        );
        var eraseHeight = keyHeight * _eraseOfKey;
        if (eraseHeight < Space.touchTarget) {
          // The bar has a floor and the keys yield to it, never the other way
          // round — a control below the touch target is not a control.
          eraseHeight = Space.touchTarget;
          keyHeight = math.min(
            keyHeight,
            (constraints.maxHeight - gutters - eraseHeight) / 3,
          );
        }
        keyHeight = math.max(keyHeight, 1.0);
        final keyWidth = keyHeight * _padAspect;

        return Center(
          child: SizedBox(
            width: keyWidth * 3 + _padGutter * 2,
            height: keyHeight * 3 + gutters + eraseHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: keyHeight * 3 + _padGutter * 2,
                  child: GridView.count(
                    crossAxisCount: 3,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: _padGutter,
                    crossAxisSpacing: _padGutter,
                    childAspectRatio: _padAspect,
                    children: digits,
                  ),
                ),
                const SizedBox(height: _padGutter),
                SizedBox(height: eraseHeight, child: erase),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Gap between pad keys. Wider than the board's own spacing on purpose: the
/// gold has to read as a FIELD the keys sit on, not as grout between them, and
/// at [Space.sm] nine white tiles closed up into one white block.
const double _padGutter = Space.md;

/// A pad key's width over its height. Slightly wider than square, which is what
/// keeps a three-column block from becoming a column of towers when the slab is
/// tall — and a tall slab is the normal case on a phone.
const double _padAspect = 1.15;

/// The erase bar's height as a fraction of a digit key's, floored at
/// [Space.touchTarget]. Subordinate to the digits, because it is used a tenth
/// as often, but never small.
const double _eraseOfKey = 0.62;

/// A pad key's glyph as a fraction of the key's own height.
///
/// Sized off the key rather than off the board because the key is what has to
/// contain it — but the two are tied together anyway: at the 375x812 target the
/// slab hands the pad an 85 dp key, which puts the pad figure at about 1.5x the
/// board figure, which is §4.35's measured 1.54x. Input targets are larger than
/// the marks they make, and so are the glyphs on them.
const double _padGlyphOfKey = 0.62;

class _PadButton extends StatefulWidget {
  final String? label;
  final IconData? icon;
  final PuzzleTokens tokens;
  final String? badge;
  final bool reduced;
  final VoidCallback onTap;

  const _PadButton({
    super.key,
    this.label,
    this.icon,
    required this.tokens,
    required this.badge,
    required this.reduced,
    required this.onTap,
  });

  @override
  State<_PadButton> createState() => _PadButtonState();
}

class _PadButtonState extends State<_PadButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The key's glyph is measured from the key, so it stays the largest
          // digit on the screen at any pad size.
          final fontSize = constraints.maxHeight * _padGlyphOfKey;
          return AnimatedContainer(
            // Fill change only — no ripple, no splash, no elevation, no scale.
            // A Material ink splash on a game key is the clearest possible tell
            // that a board was assembled out of stock widgets (§4.29, §5.1).
            duration: widget.reduced ? Duration.zero : Motion.press,
            curve: Motion.standard,
            // A key is a tile of [surface] sitting ON the slab, not a chip
            // floating on the scaffold. Against gold it needs no outline —
            // the border it used to carry existed only because a
            // `surfaceRaised` chip on a `surface` background is otherwise
            // invisible, and that is the problem this layout removes.
            decoration: BoxDecoration(
              color: _pressed ? t.pressWash : t.surface,
              borderRadius: Radii.smallAll,
            ),
            child: Stack(
              children: [
                Center(
                  child: widget.icon != null
                      ? Icon(
                          widget.icon,
                          size: fontSize * 0.8,
                          color: t.textPrimary,
                        )
                      : Text(
                          widget.label!,
                          textAlign: TextAlign.center,
                          style: Type.cellDigit.copyWith(
                            fontSize: fontSize,
                            height: 1,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                ),
                if (widget.badge != null)
                  Positioned(
                    right: Space.xs,
                    bottom: Space.xs / 2,
                    child: Text(
                      widget.badge!,
                      // Tabular, because this figure changes every time a digit
                      // is placed and a proportional one would jitter the key.
                      style: Type.cellDigit.copyWith(
                        fontSize: constraints.maxHeight * 0.16,
                        height: 1,
                        fontWeight: FontWeight.w500,
                        color: t.textDisabled,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
