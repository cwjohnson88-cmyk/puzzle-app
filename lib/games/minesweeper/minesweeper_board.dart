import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'minesweeper_module.dart';
import 'minesweeper_solver.dart';

/// Dig / flag toggle for the shell's per-game action slot (§11.5).
class MinesweeperFlagToggle extends StatefulWidget {
  final MinesweeperModule module;
  final GameSession session;

  const MinesweeperFlagToggle({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<MinesweeperFlagToggle> createState() => _MinesweeperFlagToggleState();
}

class _MinesweeperFlagToggleState extends State<MinesweeperFlagToggle> {
  MinesweeperState get _state =>
      widget.session.boardState as MinesweeperState;

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final flagging = _state.flagMode;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: Space.xs),
          child: Text(
            '${_state.flagsRemaining}',
            style: Type.timer.copyWith(color: t.textSecondary),
          ),
        ),
        IconButton(
          tooltip: flagging ? 'Placing flags' : 'Digging',
          isSelected: flagging,
          icon: Icon(
            flagging ? Icons.flag : Icons.touch_app_outlined,
            color: flagging ? t.error : t.accent,
          ),
          onPressed: () {
            setState(() => _state.flagMode = !flagging);
            widget.session.markChanged();
          },
        ),
      ],
    );
  }
}

class MinesweeperBoard extends StatefulWidget {
  final MinesweeperModule module;
  final GameSession session;

  const MinesweeperBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<MinesweeperBoard> createState() => _MinesweeperBoardState();
}

class _MinesweeperBoardState extends State<MinesweeperBoard> {
  MinesweeperState get _state =>
      widget.session.boardState as MinesweeperState;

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

  void _primary(int cell) {
    if (widget.session.isComplete) return;
    if (_state.flagMode || _setting(MinesweeperModule.flagFirst)) {
      _toggleFlag(cell);
    } else {
      _dig(cell);
    }
  }

  void _secondary(int cell) {
    if (widget.session.isComplete) return;
    if (_state.flagMode || _setting(MinesweeperModule.flagFirst)) {
      _dig(cell);
    } else {
      _toggleFlag(cell);
    }
  }

  void _toggleFlag(int cell) {
    if (_state.known[cell] == Known.revealed) return;
    if (!_state.flags.remove(cell)) _state.flags.add(cell);
    widget.session.markChanged();
  }

  void _dig(int cell) {
    if (_state.flags.contains(cell)) return;

    if (_state.known[cell] == Known.revealed) {
      if (_setting(MinesweeperModule.chordTap)) _chord(cell);
      return;
    }

    if (_state.mines[cell]) {
      // Not fatal: it costs a mistake and a star. See MinesweeperModule.
      if (_state.detonated.add(cell)) {
        _state.flags.add(cell);
        widget.session.recordMistake();
      }
      widget.session.markChanged();
      return;
    }

    MinesweeperSolver.reveal(_state.board, cell, _state.known);
    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  /// Tapping a satisfied number opens its remaining neighbours. Every
  /// Minesweeper player expects this, and without it a 99-mine board is mostly
  /// tapping.
  void _chord(int cell) {
    final board = _state.board;
    final n = board.adjacentMines(cell);
    final neighbours = board.neighbours(cell);
    final flagged =
        neighbours.where((p) => _state.flags.contains(p)).length;
    if (flagged != n) return;

    for (final p in neighbours) {
      if (_state.flags.contains(p)) continue;
      if (_state.known[p] == Known.revealed) continue;
      _dig(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final w = _state.width, h = _state.height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = ((constraints.maxWidth - Space.md * 2) / w)
            .clamp(14.0, 40.0)
            .toDouble();
        final fitted = ((constraints.maxHeight - Space.md * 2) / h)
            .clamp(14.0, 40.0)
            .toDouble();
        final size = cell < fitted ? cell : fitted;

        return Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < h; r++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var c = 0; c < w; c++)
                            _MineCell(
                              index: r * w + c,
                              state: _state,
                              tokens: t,
                              size: size,
                              onTap: _primary,
                              onLongPress: _secondary,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MineCell extends StatelessWidget {
  final int index;
  final MinesweeperState state;
  final PuzzleTokens tokens;
  final double size;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onLongPress;

  const _MineCell({
    required this.index,
    required this.state,
    required this.tokens,
    required this.size,
    required this.onTap,
    required this.onLongPress,
  });

  /// One accent-derived ramp rather than the traditional rainbow: §10 allows a
  /// single accent, and the numbers still separate by weight and shade.
  Color _numberColour(int n) {
    switch (n) {
      case 1:
        return tokens.accent;
      case 2:
        return tokens.success;
      case 3:
        return tokens.error;
      case 4:
        return tokens.accent.withValues(alpha: 0.75);
      default:
        return tokens.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final revealed = state.known[index] == Known.revealed;
    final flagged = state.flags.contains(index);
    final detonated = state.detonated.contains(index);
    final n = revealed ? state.board.adjacentMines(index) : 0;

    return GestureDetector(
      key: ValueKey('mine-cell-$index'),
      onTap: () => onTap(index),
      onLongPress: () => onLongPress(index),
      onSecondaryTap: () => onLongPress(index),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: detonated
              ? tokens.error.withValues(alpha: 0.25)
              : revealed
                  ? tokens.board
                  : tokens.surfaceRaised,
          border: Border.all(
            color: revealed ? tokens.gridLine : tokens.gridLineStrong,
            width: 0.5,
          ),
        ),
        child: Center(
          child: detonated
              ? Icon(Icons.brightness_1, size: size * 0.4, color: tokens.error)
              : flagged
                  ? Icon(Icons.flag, size: size * 0.55, color: tokens.error)
                  : (revealed && n > 0)
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$n',
                            style: Type.cellDigit.copyWith(
                              fontSize: size * 0.55,
                              fontWeight: FontWeight.w600,
                              color: _numberColour(n),
                            ),
                          ),
                        )
                      : null,
        ),
      ),
    );
  }
}
