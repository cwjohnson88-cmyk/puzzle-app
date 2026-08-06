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
      widget.session.markChanged();
      return;
    }

    _state.remember(cell);
    _state.values[cell] = digit;
    _state.pencil[cell] = 0;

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

  void _erase() {
    if (!_state.eraseSelected()) return;
    widget.session.markChanged();
  }

  /// §14 asked for desktop grid navigation to be specced before Sudoku was
  /// built, precisely because retrofitting it is painful. Arrows move, digits
  /// enter, backspace clears, space toggles pencil mode.
  void _undo() {
    if (_state.undo() == null) return;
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
            onTap: _select,
          );
          final pad = _NumberPad(
            state: _state,
            tokens: t,
            vertical: wide,
            onDigit: _enter,
            onErase: _erase,
          );

          return Padding(
            padding: const EdgeInsets.all(Space.md),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: Center(child: grid)),
                      const SizedBox(width: Space.lg),
                      pad,
                    ],
                  )
                : Column(
                    children: [
                      Expanded(child: Center(child: grid)),
                      const SizedBox(height: Space.md),
                      pad,
                    ],
                  ),
          );
        },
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
  final ValueChanged<int> onTap;

  const _Grid({
    required this.state,
    required this.tokens,
    required this.conflicts,
    required this.selected,
    required this.selectedDigit,
    required this.showPencil,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.board,
          border: Border.all(color: tokens.gridLineStrong, width: 2),
        ),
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
                          state: state,
                          tokens: tokens,
                          conflicts: conflicts,
                          selected: selected,
                          selectedDigit: selectedDigit,
                          showPencil: showPencil,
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
  }
}

class _Cell extends StatelessWidget {
  final int index;
  final SudokuState state;
  final PuzzleTokens tokens;
  final Set<int> conflicts;
  final int? selected;
  final int selectedDigit;
  final bool showPencil;
  final ValueChanged<int> onTap;

  const _Cell({
    required this.index,
    required this.state,
    required this.tokens,
    required this.conflicts,
    required this.selected,
    required this.selectedDigit,
    required this.showPencil,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = index ~/ 9;
    final c = index % 9;
    final value = state.values[index];
    final given = state.isGiven(index);
    final isSelected = selected == index;
    final inScope = selected != null && !isSelected &&
        (selected! ~/ 9 == r ||
            selected! % 9 == c ||
            _box(selected!) == _box(index));
    final sameDigit =
        selectedDigit != 0 && value == selectedDigit && !isSelected;

    // A wrong digit usually does NOT duplicate anything in its row, column or
    // box, so the duplicate highlight alone left most mistakes looking exactly
    // like correct answers — while still silently costing the player a star.
    // If the shell is going to count it, the board has to show it.
    final isWrong = !given && value != 0 && value != state.solution[index];

    final Color background;
    if (isSelected) {
      background = tokens.accentMuted;
    } else if (isWrong && conflicts.contains(index)) {
      background = tokens.error.withValues(alpha: 0.16);
    } else if (sameDigit) {
      background = tokens.accentMuted.withValues(alpha: 0.5);
    } else if (inScope) {
      background = tokens.gridLine.withValues(alpha: 0.35);
    } else {
      background = tokens.cellEmpty;
    }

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
      textColor = tokens.textPrimary;
    } else if (isWrong) {
      textColor = tokens.error;
    } else {
      textColor = tokens.accent;
    }

    return GestureDetector(
      key: ValueKey('sudoku-cell-$index'),
      onTap: () => onTap(index),
      child: Container(
        decoration: BoxDecoration(
          color: background,
          border: Border(
            // Heavier rules on the 3x3 boundaries. §10 allows exactly this
            // much structure and nothing decorative.
            right: BorderSide(
              color: c % 3 == 2 && c != 8
                  ? tokens.gridLineStrong
                  : tokens.gridLine,
              width: c % 3 == 2 && c != 8 ? 1.5 : 0.5,
            ),
            bottom: BorderSide(
              color: r % 3 == 2 && r != 8
                  ? tokens.gridLineStrong
                  : tokens.gridLine,
              width: r % 3 == 2 && r != 8 ? 1.5 : 0.5,
            ),
          ),
        ),
        child: Center(
          child: value != 0
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text(
                      '$value',
                      style: Type.cellDigit.copyWith(
                        fontSize: 24,
                        fontWeight:
                            given ? FontWeight.w600 : FontWeight.w400,
                        color: textColor,
                      ),
                    ),
                  ),
                )
              : (showPencil && state.pencil[index] != 0
                  ? _PencilMarks(
                      mask: state.pencil[index],
                      color: tokens.textSecondary,
                    )
                  : const SizedBox.shrink()),
        ),
      ),
    );
  }

  static int _box(int i) => (i ~/ 27) * 3 + (i % 9) ~/ 3;
}

class _PencilMarks extends StatelessWidget {
  final int mask;
  final Color color;

  const _PencilMarks({required this.mask, required this.color});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest.shortestSide / 3.4;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var row = 0; row < 3; row++)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var col = 0; col < 3; col++)
                    SizedBox(
                      width: size,
                      height: size,
                      child: Center(
                        child: mask & bitOf(row * 3 + col + 1) != 0
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${row * 3 + col + 1}',
                                  style: Type.cellDigit.copyWith(
                                    fontSize: 10,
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
      },
    );
  }
}

class _NumberPad extends StatelessWidget {
  final SudokuState state;
  final PuzzleTokens tokens;
  final bool vertical;
  final ValueChanged<int> onDigit;
  final VoidCallback onErase;

  const _NumberPad({
    required this.state,
    required this.tokens,
    required this.vertical,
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
    final buttons = <Widget>[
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
            onTap: () => onDigit(d),
          )
        else
          // Keyed per digit: nine finished digits meant nine identical keys,
          // and a lazy grid cannot tell those siblings apart.
          SizedBox.shrink(key: ValueKey('sudoku-pad-done-$d')),
      _PadButton(
        key: const ValueKey('sudoku-pad-erase'),
        label: '⌫',
        tokens: tokens,
        badge: null,
        onTap: onErase,
      ),
    ];

    if (vertical) {
      return SizedBox(
        width: 120,
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          mainAxisSpacing: Space.sm,
          crossAxisSpacing: Space.sm,
          children: buttons,
        ),
      );
    }

    // Height is computed, not guessed. A fixed 116 clipped the bottom row of
    // keys on a 360dp phone, and SafeArea keeps it clear of the gesture bar.
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const columns = 5;
          const aspect = 1.1;
          final keyWidth =
              (constraints.maxWidth - Space.sm * (columns - 1)) / columns;
          final rowHeight = keyWidth / aspect;
          return SizedBox(
            height: rowHeight * 2 + Space.sm,
            child: GridView.count(
              crossAxisCount: columns,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: Space.sm,
              crossAxisSpacing: Space.sm,
              childAspectRatio: aspect,
              children: buttons,
            ),
          );
        },
      ),
    );
  }
}

class _PadButton extends StatelessWidget {
  final String label;
  final PuzzleTokens tokens;
  final String? badge;
  final VoidCallback onTap;

  const _PadButton({
    super.key,
    required this.label,
    required this.tokens,
    required this.badge,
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
          decoration: BoxDecoration(
            borderRadius: Radii.smallAll,
            border: Border.all(color: tokens.gridLine),
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  label,
                  style: Type.cellDigit.copyWith(
                    fontSize: 20,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  right: 3,
                  bottom: 1,
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 9,
                      color: tokens.textDisabled,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
