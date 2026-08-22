import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'sudoku_module.dart';
import 'sudoku_solver.dart';

/// The shell's per-game action slot (§11.5) — deliberately empty now.
///
/// Undo, Erase and the pencil toggle used to be three stock [IconButton]s in
/// the white app bar above the board. good-sudoku/00.png has *nothing* above
/// its board and puts every control inside the saturated slab — Undo, the two
/// pencils, the cross-out and Hint stacked in a column beside the 3x3 — which
/// is also what §4.39 asks for: the board keeps the screen and the controls
/// colour-block into one region beneath it. Three grey Material glyphs
/// floating on white scaffold were the last piece of stock chrome on this
/// surface, and at 375 px they were also the smallest targets on it.
///
/// They now live on the gold slab as [_ToolKey]s; see [_NumberPad._tools].
/// These three classes stay because `SudokuModule.buildActions` names them and
/// that file is not this surface's to edit — each builds nothing, so the bar
/// is left with back, the level name, the clock and the overflow. When the
/// module is next touched, delete `buildActions` and these three with it.
class SudokuPencilToggle extends StatelessWidget {
  final GameSession session;

  const SudokuPencilToggle({super.key, required this.session});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// See [SudokuPencilToggle]: erase moved onto the slab.
///
/// It carries the board's only backspace glyph now. The pad used to draw one
/// as a full-width bar under the digits *and* the app bar drew a second one
/// four inches above it, which is the same mark twice on one screen.
class SudokuEraseButton extends StatelessWidget {
  final GameSession session;

  const SudokuEraseButton({super.key, required this.session});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// See [SudokuPencilToggle]: undo moved onto the slab.
class SudokuUndoButton extends StatelessWidget {
  final GameSession session;

  const SudokuUndoButton({super.key, required this.session});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// [c] at [factor] of its own alpha.
///
/// Scaling a token's own alpha rather than writing a new one keeps the
/// light/dark relationship intact: `accentMuted` is 0.14 in light and 0.20 in
/// dark for contrast reasons, and a fixed replacement alpha would throw that
/// away. Every wash below stays inside §2.5's quiet band (1.0-1.35:1 on the
/// board) in both themes.
Color _fade(Color c, double factor) => c.withValues(alpha: c.a * factor);

/// The middle tier of the selection hierarchy: every other copy of the digit
/// the player is holding.
///
/// It has to be a clear step louder than [PuzzleTokens.peerWash] and still sit
/// under §2.5's 1.35:1 ceiling, and those two demands land on different numbers
/// in the two themes because [PuzzleTokens.accentMuted] is not the same strength
/// in both — 0.14 over white, 0.20 over the dark board.
///
/// Measured against the board, across all six accents of each theme:
///
/// - Light: full `accentMuted` is **1.234-1.257:1** — comfortably inside the
///   band and a real step above `peerWash`'s 1.132:1. It used to be scaled to
///   0.75, which measured 1.17:1 against that same 1.13:1, i.e. the two tiers
///   were the same whisper and the same-digit highlight did nothing.
/// - Dark: full `accentMuted` measures **1.444-1.517:1**, which is inside
///   §4.28's forbidden 1.4-6:1 band and therefore not available at any accent.
///   0.75 measures 1.291-1.347:1 against a peer wash of 1.097:1 — already two
///   obviously separate steps, and the most the dark board's ceiling allows.
///
/// The board is asked which theme it is rather than [Theme], because the wash is
/// composited onto the board and that is the surface the numbers were measured
/// against. Only ever called for the handful of cells that hold the selected
/// digit, never for all 81.
/// The wash on every cell holding the selected digit.
///
/// This used to be `accentMuted`, which landed 20 in 255 from the peer wash
/// flooding the selected cell's whole row, column and box — measured off a
/// capture. Two pale blues that close read as one, and the player who asked for
/// this feature reported it as not working at all while it was on and running.
/// It is a real tint of the accent now: matching digits are the second loudest
/// thing on the board, after the selected cell itself.
Color _sameDigitWash(PuzzleTokens t) => _fade(
      t.accent,
      t.board.computeLuminance() > 0.5 ? 0.34 : 0.42,
    );

/// Ceiling on a digit key. See the slab layout for why it exists.
const double _padKeyMax = 64.0;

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
      // A pencil mark only shows on an empty cell, so toggling one on a cell
      // that already holds a digit does nothing visible — but it still recorded
      // a phantom move the next Undo would silently spend. Ignore it.
      if (_state.values[cell] != 0) return;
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

    final correct = digit == _state.solution[cell];
    final bit = bitOf(digit);
    final autoRemove = correct && _setting(SudokuModule.autoRemoveCandidates);

    // Snapshot every cell this entry will touch BEFORE touching any of them:
    // the entered cell, plus the peers whose pencil marks auto-remove is about
    // to strip. Remembering only the entered cell used to let one Undo revert
    // the digit while leaving those peer marks destroyed for good.
    _state.rememberGroup([
      cell,
      if (autoRemove)
        for (final p in peers[cell])
          if (_state.pencil[p] & bit != 0) p,
    ]);

    _state.values[cell] = digit;
    _state.pencil[cell] = 0;

    // A correct digit LANDS: it squash-settles into the cell and the entry
    // reads as having weight. A wrong one does not — it simply stains the cell
    // red (§4.30, §4.32). That difference is the whole of the feedback; the
    // board never blocks, reverts, shakes or nags.
    _settleCell = cell;
    _settleToken++;
    _settleCorrect = correct;

    if (!correct) {
      // Counting a wrong digit as a mistake is what makes the star thresholds
      // in §5 mean anything.
      widget.session.recordMistake();
    } else if (autoRemove) {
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

  /// One path for the pencil toggle, whether it arrives from the slab key or
  /// from the space bar. It used to exist twice — once inline in [_onKey] and
  /// once inside the app-bar widget's own [State] — which is how the two ended
  /// up able to disagree about which of them owned the mode.
  void _togglePencil() {
    setState(() => _state.pencilMode = !_state.pencilMode);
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

    // The keys below act on a cell. If the board was typed into before any cell
    // was tapped, default the caret to the first playable cell — otherwise the
    // first digit or backspace on a freshly opened board was silently dropped,
    // because _enter/_erase bail on a null selection. (Arrows already handle a
    // null selection through `current` above.)
    if (_state.selected == null) {
      var target = 0;
      while (target < 80 && _state.isGiven(target)) {
        target++;
      }
      _select(target);
    }

    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0) {
      _erase();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.space) {
      _togglePencil();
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
    // Always on, no longer a setting: a wrong digit that also duplicates one in
    // its row/column/box gets a deeper red stain than a lone wrong one. Only a
    // wrong (red) cell is ever in this set, so it never restains a correct cell
    // — see the retired 'Highlight duplicates' note in SudokuModule.
    final conflicts = _state.conflicts();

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
            // Two clearly-different digit sizes. These are multipliers on the
            // §4.34 base of 0.6-of-cell: Normal is a touch smaller (0.52) and
            // Large a good step bigger (0.70), both sized so the line box stays
            // inside the cell so the figure never clips and reads as centred.
            scale: _module.shell.settingValue<String>(
                        _module.id, SudokuModule.tileSize) ==
                    'Large'
                ? 1.17
                : 0.87,
            onTap: _select,
          );
          final pad = _NumberPad(
            state: _state,
            tokens: t,
            vertical: wide,
            reduced: reduced,
            // Undo and erase go dead rather than disappearing, so the column
            // never shuffles under a thumb (§4.31). Both are pointless once
            // the puzzle is solved, which is the same rule the app-bar
            // buttons used to apply.
            canUndo: _state.canUndo && !widget.session.isComplete,
            canErase: _state.canEraseSelected && !widget.session.isComplete,
            pencilOn: _state.pencilMode,
            onDigit: _enter,
            onErase: _erase,
            onUndo: _undo,
            onPencil: _togglePencil,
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
          // The slab is exactly as tall as the keys need and no taller. It
          // used to take everything the board left, which was fine while a key
          // grew to fill it — but keys have a ceiling now, so the leftover
          // showed up as a band of empty gold under a small keypad. The board
          // gets the surplus instead and stays centred in it.
          final slabHeight = math.max(
            _slabFloor,
            _padKeyMax * 3 +
                _padGutter * 2 +
                Space.md * 2 +
                MediaQuery.paddingOf(context).bottom,
          );
          return Column(
            children: [
              Expanded(
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Center(child: grid),
                ),
              ),
              SizedBox(
                height: math.min(slabHeight, constraints.maxHeight - boardSide),
                child: _ControlSlab(child: pad),
              ),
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

/// And the slab never gets less than this, whatever the board would like.
/// Three rows of keys and the two gutters between them need 164 logical pixels
/// before a key drops under §4.35's 44 dp target, and the slab's own padding is
/// on top of that. The margin above that floor is deliberate: it is what lets
/// the keys grow toward square on a tall phone instead of leaving a band of
/// empty gold, and it is unchanged from when an erase bar lived down here, so
/// dropping the bar did not move the board by a pixel at 375x812.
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
  final double scale;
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
    required this.scale,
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
                                scale: scale,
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
  final double scale;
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
    required this.scale,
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

    // Selection is one hue at three intensities, and the tiers are separated by
    // real distance rather than by a hairline (§4.27). sudoku-com/01.png does
    // exactly this — selected cell, matching digits, peer row/column/box — with
    // three tints of one blue and no borders anywhere:
    //
    //   selected    solid [accent]      6.42-8.86:1 light / 7.90-9.60:1 dark
    //   same digit  [_sameDigitWash]    1.23-1.26:1 light / 1.29-1.35:1 dark
    //   peers       [peerWash]          1.13:1 light / 1.10:1 dark
    //
    // The active cell used to be `accentMuted` plus a 1.5 px ring, which put it
    // within 0.05 of the peer wash flooding its own row, column and box — the
    // border was carrying 100% of "where is my cursor", and on a phone-sized
    // capture you had to hunt the board for it. A solid fill leaves §2.5's
    // forbidden 1.4-6:1 band on the OTHER side, so the bimodal rule still
    // holds: board state is either a whisper or it is louder than the ink.
    // Ordered loudest first.
    final Color background;
    if (isSelected && !isWrong) {
      background = t.accent;
    } else if (_pressed) {
      background = t.pressWash;
    } else if (isWrong) {
      // A duplicate of a wrong digit gets the stronger stain; a lone wrong
      // digit still gets one, because that is the common case and it used to
      // look exactly like a correct answer.
      //
      // This outranks selection, and that is deliberate: red means WRONG, and
      // an accent fill would either bury the stain or force the digit off
      // [error] — measured, the light error red against the six light accents
      // is 1.00 / 1.02 / 1.08 / 1.10 / 1.19 / 1.36:1, so on four of the six the
      // red digit would be literally invisible on the fill. The selected wrong
      // cell keeps the ring instead (see below).
      background = widget.conflicts.contains(index)
          ? _fade(t.error, 0.16)
          : _fade(t.error, 0.08);
    } else if (sameDigit) {
      background = _sameDigitWash(t);
    } else if (inScope) {
      background = t.peerWash;
    } else {
      background = t.cellEmpty;
    }

    // The ring survives in exactly one place: the cell that is selected AND
    // wrong, which is the one cell the accent fill above cannot claim. It is
    // also the only cell that still needs a ring — the red stain already makes
    // it the loudest thing on the board, so the ring is not answering "where am
    // I", only "which of my mistakes is armed", which matters the moment there
    // are two of them and erase acts on one. Everywhere else the fill does the
    // work and there is no border at all, as in sudoku-com/01.png.
    //
    // Still drawn as a foreground decoration and still present as a transparent
    // border when it is off, so it costs the cell's content no space, nothing
    // reflows when it appears, and the AnimatedContainer has something to
    // interpolate rather than a null to snap through.
    final ring = isSelected && isWrong ? t.accent : _fade(t.accent, 0);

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
    //
    // So it is tested FIRST, ahead of the selection's inverted ink. A given can
    // never be wrong (`isWrong` requires `!given`), so moving the test up the
    // chain changes nothing about which cells are red — it only guarantees that
    // selecting a mistake in order to erase it can never wash the red off it.
    final Color textColor;
    if (isWrong) {
      textColor = t.error;
    } else if (isSelected) {
      // Inverted, because the cell underneath is now a solid accent block.
      // [surface] is the one ink guaranteed to clear 4.5:1 on it in both
      // themes — white on the light accents is 6.42-8.86:1, near-black on the
      // dark ones is 8.21-9.97:1 — and it costs no new token.
      textColor = t.surface;
    } else if (given) {
      textColor = t.textPrimary;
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
      // §4.34: the primary glyph occupies ~0.6 of its cell height by default. A
      // figure is ~0.72 em tall in a grotesque, so the point size is the glyph
      // height divided by that. widget.scale sets the fraction per the "Tile
      // size" choice (0.52 or 0.70 of the cell). Both keep the line box (= the
      // point size) below the cell height, so the digit centres via the cell's
      // own centre alignment and never clips.
      content = Text(
        '$value',
        textAlign: TextAlign.center,
        style: Type.cellDigit.copyWith(
          fontSize: widget.side * Type.glyphOfCell * widget.scale / _figureOfEm,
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
        // Candidates invert on the selected cell for the same reason the digit
        // does, and this is the common case rather than an edge one — a cell
        // you have pencilled into is exactly the cell you come back and tap.
        // [textSecondary] on a solid accent block is unreadable in both themes.
        color: isSelected ? t.surface : t.textSecondary,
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
  final bool canUndo;
  final bool canErase;
  final bool pencilOn;
  final ValueChanged<int> onDigit;
  final VoidCallback onErase;
  final VoidCallback onUndo;
  final VoidCallback onPencil;

  const _NumberPad({
    required this.state,
    required this.tokens,
    required this.vertical,
    required this.reduced,
    required this.canUndo,
    required this.canErase,
    required this.pencilOn,
    required this.onDigit,
    required this.onErase,
    required this.onUndo,
    required this.onPencil,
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

    if (vertical) {
      // Landscape: the same 3x3 block and the same tool column beside it, at a
      // fixed key size, because the slab beside a landscape board has height to
      // spare and no reason to stretch.
      const keySide = 56.0;
      final toolWidth = math.max(keySide * _toolOfKey, Space.touchTarget);
      const blockSide = keySide * 3 + _padGutter * 2;
      return SizedBox(
        width: toolWidth + _padGutter + blockSide,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tools(width: toolWidth, height: keySide),
            const SizedBox(width: _padGutter),
            SizedBox(
              width: blockSide,
              height: blockSide,
              child: GridView.count(
                crossAxisCount: 3,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: _padGutter,
                crossAxisSpacing: _padGutter,
                children: digits,
              ),
            ),
          ],
        ),
      );
    }

    // Three columns, not five: the pad is a Sudoku box, which is the shape
    // good-sudoku/00.png reaches for too, and it is the only arrangement that
    // fills a slab this tall with keys instead of air. Five columns on a 375
    // phone left 62 dp of key width and no way to spend the height.
    //
    // The tools stand in a narrow column on the LEFT of that box, exactly as
    // good-sudoku/00.png stacks Undo, its two pencils, the cross-out and Hint
    // beside its own 3x3. Erase no longer gets a bar of its own beneath the
    // digits: it is one of the three tools now, and the bar was drawing a
    // second backspace glyph on a screen that already had one in the app bar.
    return LayoutBuilder(
      builder: (context, constraints) {
        // Size is computed, not guessed. A fixed 116 clipped the bottom row of
        // keys on a 360 dp phone; a fixed anything is wrong when the slab is
        // whatever the board did not take.
        //
        // Width first, because the row is what is tight: three digit columns,
        // one tool column at [_toolOfKey] of their width, and a gutter between
        // every neighbouring pair.
        const gutters = _padGutter * 3;
        var keyWidth = (constraints.maxWidth - gutters) / (3 + _toolOfKey);
        var toolWidth = keyWidth * _toolOfKey;
        if (toolWidth < Space.touchTarget) {
          // The tool column has a floor and the digits yield to it, never the
          // other way round — a control below the touch target is not a
          // control (§4.35). Only bites below about 340 dp of slab width.
          toolWidth = Space.touchTarget;
          keyWidth = (constraints.maxWidth - gutters - toolWidth) / 3;
        }
        // A key has a ceiling as well as a floor. The slab takes whatever the
        // board leaves, and on a tall phone that was enough to inflate every
        // digit to about 95dp — a keypad louder than the puzzle, and the first
        // thing a player asked to have shrunk. Past this the slab keeps the
        // spare height as air instead of spending it on the keys.
        keyWidth = math.max(math.min(keyWidth, _padKeyMax), 1.0);
        toolWidth = math.max(keyWidth * _toolOfKey, Space.touchTarget);

        // Then height: three rows and the two gutters between them.
        final heightLimit = (constraints.maxHeight - _padGutter * 2) / 3;
        var keyHeight = math.min(keyWidth / _padAspect, heightLimit);
        if (heightLimit > keyHeight) {
          // A slab with height to spare spends it on the keys rather than
          // leaving a band of empty gold — but a key never grows past square,
          // because a column of towers is what [_padAspect] exists to stop.
          keyHeight = math.min(heightLimit, keyWidth);
        }
        keyHeight = math.max(math.min(keyHeight, _padKeyMax), 1.0);

        return Center(
          child: SizedBox(
            width: toolWidth + keyWidth * 3 + gutters,
            height: keyHeight * 3 + _padGutter * 2,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tools(width: toolWidth, height: keyHeight),
                const SizedBox(width: _padGutter),
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 3,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: _padGutter,
                    crossAxisSpacing: _padGutter,
                    childAspectRatio: keyWidth / keyHeight,
                    children: digits,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The left-hand tool column (§4.39), one key per row of the 3x3 beside it.
  ///
  /// Order is good-sudoku/00.png's: the abstract function on top, then the
  /// control that changes what a tap writes, then the destructive one at the
  /// bottom and furthest from the digits.
  Widget _tools({required double width, required double height}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // §4.37: the two abstract functions in the reference toolbar ("Undo",
        // "Hint") are labelled with WORDS, and only the keys that make a mark
        // are labelled with that mark. Undo leaves no mark, so no glyph can
        // honestly stand for it — a curly arrow is a picture of the idea, not
        // of the result. It gets the word, as good-sudoku's does.
        _ToolKey(
          buttonKey: const ValueKey('sudoku-undo'),
          tokens: tokens,
          reduced: reduced,
          width: width,
          height: height,
          label: 'Undo',
          tooltip: 'Undo',
          onTap: canUndo ? onUndo : null,
        ),
        const SizedBox(height: _padGutter),
        _ToolKey(
          buttonKey: const ValueKey('sudoku-pencil'),
          tokens: tokens,
          reduced: reduced,
          width: width,
          height: height,
          icon: pencilOn ? Icons.edit : Icons.edit_outlined,
          // §4.37 again, from the other side: this key DOES make a mark, so it
          // is drawn in the colour of the mark it makes. [_PencilMarks] draws
          // candidates in [PuzzleTokens.textSecondary]; so does the pencil.
          markColor: tokens.textSecondary,
          toggle: pencilOn,
          tooltip: pencilOn ? 'Pencil marks on' : 'Pencil marks off',
          onTap: onPencil,
        ),
        const SizedBox(height: _padGutter),
        // The one erase control on the screen, answering to both of the names
        // the two it replaced were found by: the pad's key and the shell's
        // button are now the same key, which is the whole point of the change.
        KeyedSubtree(
          key: const ValueKey('sudoku-pad-erase'),
          child: _ToolKey(
            buttonKey: const ValueKey('sudoku-erase'),
            tokens: tokens,
            reduced: reduced,
            width: width,
            height: height,
            // The mark this key makes is the removal of a digit, and this is
            // the glyph the app already erased with (§4.37) — one icon for one
            // action, in one family, drawn once. It used to be a bare '⌫'
            // character, which renders as tofu in any face that lacks it.
            icon: Icons.backspace_outlined,
            tooltip: 'Erase',
            onTap: canErase ? onErase : null,
          ),
        ),
      ],
    );
  }
}

/// A tool key on the gold slab: same tile of [PuzzleTokens.surface], same
/// [Radii.small] corner and same press-fill as a digit key, at [_toolOfKey] of
/// its width so the digits stay the loudest thing in the region.
///
/// It is an [IconButton] rather than the digits' bare [GestureDetector] for one
/// reason: enabled/disabled. A tool can be dead — there is nothing to undo, the
/// selected cell is a given — and `onPressed: null` is the one encoding of that
/// which reaches assistive technology as well as the eye. Every part of
/// Material's own look is then switched off explicitly below, because a stock
/// ink splash on a game key is the clearest possible tell that a board was
/// assembled out of stock widgets (§4.29, §5.1).
class _ToolKey extends StatelessWidget {
  final Key buttonKey;
  final PuzzleTokens tokens;
  final bool reduced;
  final double width;
  final double height;

  /// Exactly one of these two. A word for an abstract function, a glyph for a
  /// key that makes a mark (§4.37).
  final String? label;
  final IconData? icon;

  /// The colour of the mark this key produces, when it produces one. Null
  /// means the key makes no mark of its own and takes [PuzzleTokens.textPrimary].
  final Color? markColor;

  /// Non-null only on a key with an on/off state to declare (§4.38).
  final bool? toggle;
  final String tooltip;
  final VoidCallback? onTap;

  const _ToolKey({
    required this.buttonKey,
    required this.tokens,
    required this.reduced,
    required this.width,
    required this.height,
    this.label,
    this.icon,
    this.markColor,
    this.toggle,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final enabled = onTap != null;
    // Glyphs are measured from the SHORT side of the key, unlike the digits'
    // which are measured from the height: a tool key is a tall narrow tile and
    // sizing its icon off the height would push it out through the sides.
    final short = math.min(width, height);
    final ink = enabled ? (markColor ?? t.textPrimary) : t.textDisabled;

    Widget content = icon != null
        ? Icon(icon, size: short * _toolGlyphOfKey, color: ink)
        : Text(
            label!,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: TextStyle(
              fontFamily: Type.family,
              fontSize: short * _toolLabelOfKey,
              height: 1,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          );

    if (toggle != null) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          const SizedBox(height: Space.xs / 2),
          _OnOffBadge(
            on: toggle!,
            tokens: t,
            width: width * _toolBadgeOfKey,
            fontSize: short * _toolBadgeGlyphOfKey,
          ),
        ],
      );
    }

    final transparent = _fade(t.surface, 0);
    return SizedBox(
      width: width,
      height: height,
      child: IconButton(
        key: buttonKey,
        tooltip: tooltip,
        onPressed: onTap,
        // Every measurement above is a fraction of the key, so at any sane slab
        // size this scales by exactly 1.0 and does nothing. It exists for the
        // insane ones: a slab under ~250 dp wide drives the key small enough
        // that the glyph-plus-badge stack would be a logical pixel or two taller
        // than the box, and a RenderFlex overflow is an exception, not a
        // cosmetic complaint.
        icon: FittedBox(fit: BoxFit.scaleDown, child: content),
        style: ButtonStyle(
          // A key is a tile of [surface] sitting ON the slab, exactly like a
          // digit key, and the press is a fill change and nothing else.
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.pressed) ? t.pressWash : t.surface,
          ),
          // No state layer, no splash, no hover tint, no elevation, no M3
          // surface tint. Written as a token at zero alpha rather than
          // `Colors.transparent` because §0.2 permits no colour literal in a
          // widget.
          overlayColor: WidgetStatePropertyAll(transparent),
          shadowColor: WidgetStatePropertyAll(transparent),
          surfaceTintColor: WidgetStatePropertyAll(transparent),
          splashFactory: NoSplash.splashFactory,
          elevation: const WidgetStatePropertyAll<double>(0),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(Space.xs)),
          minimumSize: const WidgetStatePropertyAll(Size.zero),
          maximumSize: const WidgetStatePropertyAll(Size.infinite),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: Radii.smallAll),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          // Material animates a background change over kThemeChangeDuration
          // (200 ms) unless told otherwise; §4.29 caps a press at 90 ms.
          animationDuration: reduced ? Duration.zero : Motion.press,
        ),
      ),
    );
  }
}

/// A toggle's state, declared in words (§4.38).
///
/// sudoku-com/00.png against 04.png is the reference: the Notes control carries
/// a badge reading OFF in a grey outline and ON filled solid, and the state is
/// legible in a 375-px-wide screenshot without zooming. What this replaced was
/// `IconButton(isSelected:)` swapping `Icons.edit_outlined` for `Icons.edit`
/// inside Material 3's own tonal container — a pale round blob behind a glyph
/// that differs from the other one by two pixels of stroke. On a phone-width
/// bar there was no way to tell pencil mode was on except by trying it.
///
/// Both states occupy exactly the same box, so turning the toggle on moves
/// nothing (§4.31), and both carry the state twice over — fill AND word — so
/// colour is never the only channel (§5.4). The corner is [Radii.small], not
/// [Radii.chromePill]: this badge sits on the play surface, where §10's 8 px
/// cap applies and the `chrome*` radii are forbidden.
class _OnOffBadge extends StatelessWidget {
  final bool on;
  final PuzzleTokens tokens;
  final double width;
  final double fontSize;

  const _OnOffBadge({
    required this.on,
    required this.tokens,
    required this.width,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Container(
      width: width,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        // Filled ON, outlined OFF. The outline is drawn in both states at the
        // same weight so the badge never changes size.
        color: on ? t.accent : _fade(t.accent, 0),
        borderRadius: Radii.smallAll,
        border: Border.all(
          color: on ? t.accent : t.textDisabled,
          width: Strokes.hairline,
        ),
      ),
      child: Text(
        on ? 'ON' : 'OFF',
        textAlign: TextAlign.center,
        maxLines: 1,
        style: TextStyle(
          fontFamily: Type.family,
          fontSize: fontSize,
          height: 1,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          // On the filled state the badge is a solid accent block, so the ink
          // inverts for the same reason the selected cell's digit does:
          // [surface] is the one ink guaranteed to clear 4.5:1 on every accent
          // in both themes.
          color: on ? t.surface : t.textDisabled,
        ),
      ),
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

/// A tool key's width as a fraction of a digit key's, floored at
/// [Space.touchTarget]. Subordinate to the digits, because between them the
/// three tools are used a fraction as often, but never small — and narrower
/// than the digits is exactly the proportion good-sudoku/00.png draws its own
/// Undo / pencil / cross-out / Hint column at.
const double _toolOfKey = 0.62;

/// A tool key's glyph as a fraction of the key's SHORT side.
const double _toolGlyphOfKey = 0.44;

/// A tool key's word label as a fraction of the key's short side. Smaller than
/// the glyph because "Undo" has to fit across the narrow axis, not down it.
const double _toolLabelOfKey = 0.26;

/// The ON/OFF badge's width as a fraction of the tool key's, and its type as a
/// fraction of the key's short side. Fixed width in both states so the badge
/// cannot resize when it flips.
const double _toolBadgeOfKey = 0.66;
const double _toolBadgeGlyphOfKey = 0.20;

/// A pad key's glyph as a fraction of the key's own height.
///
/// Sized off the key rather than off the board because the key is what has to
/// contain it — but the two are tied together anyway: at the 375x812 target the
/// slab hands the pad an 85 dp key, which puts the pad figure at about 1.5x the
/// board figure, which is §4.35's measured 1.54x. Input targets are larger than
/// the marks they make, and so are the glyphs on them.
const double _padGlyphOfKey = 0.62;

class _PadButton extends StatefulWidget {
  final String label;
  final PuzzleTokens tokens;
  final String? badge;
  final bool reduced;
  final VoidCallback onTap;

  const _PadButton({
    super.key,
    required this.label,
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
                  child: Text(
                    widget.label,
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
