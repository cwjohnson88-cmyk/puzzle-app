import 'dart:math' as math;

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
    if (_state.lost) return;
    if (_state.known[cell] == Known.revealed) return;
    if (!_state.flags.remove(cell)) _state.flags.add(cell);
    widget.session.markChanged();
  }

  void _dig(int cell) {
    if (_state.lost) return;
    if (_state.flags.contains(cell)) return;

    // Breaking ground. The board starts fully closed, so the first tap spends
    // the puzzle's guaranteed opening and cannot kill.
    if (!_state.started) {
      _state.beginAt(cell);
      widget.session.markChanged();
      if (_state.isSolved) widget.session.markComplete();
      return;
    }

    if (_state.known[cell] == Known.revealed) {
      if (_setting(MinesweeperModule.chordTap)) _chord(cell);
      return;
    }

    if (_state.mines[cell]) {
      // One is enough. Minesweeper has always been a game you can lose, and
      // taking the loss away took the tension out of every tap — a mine cost a
      // star and the run carried on. The whole field goes up, every other mine
      // shows, and the only way on is to start the level again.
      _state.detonated.add(cell);
      _state.lost = true;
      widget.session.recordMistake();
      widget.session.markChanged();
      return;
    }

    MinesweeperSolver.reveal(_state.board, cell, _state.known);
    widget.session.markChanged();
    if (_state.isSolved) widget.session.markComplete();
  }

  /// Puts the level back to its opening position, same mines, same layout.
  void _retry() {
    for (var i = 0; i < _state.known.length; i++) {
      _state.known[i] = Known.hidden;
    }
    _state.flags.clear();
    _state.detonated.clear();
    _state.lost = false;
    widget.session.markChanged();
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

    // A lost game is not a board with a notice on it. The field goes away and
    // all that is left is the mine that ended it and the way back in.
    if (_state.lost) return _GameOver(tokens: t, onRetry: _retry);

    return LayoutBuilder(
      builder: (context, constraints) {
        // The floor is a touch target, not a pixel budget. Expert is 30 cells
        // wide, so fitting it to a phone gave 11dp cells — clamped up to 14,
        // which is still a third of a fingertip, on the one game where a
        // mis-tap detonates a mine and costs a mistake. The board has always
        // been inside scroll views; it just shrank itself out of usability
        // before they got a chance to work.
        const minTap = 34.0;
        final cell = ((constraints.maxWidth - Space.md * 2) / w)
            .clamp(minTap, 40.0)
            .toDouble();
        final fitted = ((constraints.maxHeight - Space.md * 2) / h)
            .clamp(minTap, 40.0)
            .toDouble();
        // The "Tile size" setting scales the cell up; the board already sits in
        // a two-axis scroll view, so a bigger board simply scrolls.
        final scale = tileScaleFor(widget.module.shell
            .settingValue<String>(widget.module.id, tileSizeSetting));
        final size = (cell < fitted ? cell : fitted) * scale;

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

/// The whole screen once a mine has gone off.
///
/// It replaces the field rather than covering it. A translucent sheet over a
/// live-looking board reads as "you can still play this" — you cannot, and the
/// mine should be the only thing on screen.
class _GameOver extends StatelessWidget {
  final PuzzleTokens tokens;
  final VoidCallback onRetry;

  const _GameOver({required this.tokens, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: tokens.surface,
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size.square(148),
              painter: _MinePainter(color: tokens.error),
            ),
            const SizedBox(height: Space.xl),
            Text(
              'Boom',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'One mine ends the game.',
              style: TextStyle(color: tokens.textSecondary),
            ),
            const SizedBox(height: Space.xl),
            FilledButton.icon(
              key: const ValueKey('mine-retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
              // Padding only. A raw TextStyle here would carry no family and
              // the label would fall back to the platform face — the same trap
              // the Kakuro clue painter fell into.
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xl,
                  vertical: Space.md,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A mine: round body, spikes, and a glint. Drawn rather than borrowed from an
/// icon font, because Material has no bomb — the board used to put a plain
/// filled circle there, which reads as a counter, not as the thing that just
/// went off.
class _MinePainter extends CustomPainter {
  final Color color;

  _MinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final body = size.shortestSide * 0.32;
    final spike = size.shortestSide * 0.5;
    final paint = Paint()..color = color;

    final stroke = Paint()
      ..color = color
      ..strokeWidth = size.shortestSide * 0.11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(
        centre + Offset(math.cos(a), math.sin(a)) * (body * 0.7),
        centre + Offset(math.cos(a), math.sin(a)) * spike,
        stroke,
      );
    }
    canvas.drawCircle(centre, body, paint);
    canvas.drawCircle(
      centre + Offset(-body * 0.34, -body * 0.34),
      body * 0.22,
      Paint()..color = const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_MinePainter old) => old.color != color;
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
          // Undug ground has to read as a lid, not as a slightly different
          // white. Measured on the captures, `surfaceRaised` against `board`
          // was a luminance gap of 9 in 255 — under four percent, for the one
          // distinction the whole game is played on. It is a solid tone now,
          // with a light top-left edge and a dark bottom-right one so the
          // frontier between dug and undug reads at a glance, the way a
          // physical minesweeper board always has.
          color: detonated
              ? tokens.error.withValues(alpha: 0.25)
              : revealed
                  ? tokens.board
                  : tokens.gridLine,
          border: revealed
              ? Border.all(color: tokens.gridLine, width: 0.5)
              : Border(
                  top: BorderSide(
                    color: tokens.surface.withValues(alpha: 0.9),
                    width: size * 0.08,
                  ),
                  left: BorderSide(
                    color: tokens.surface.withValues(alpha: 0.9),
                    width: size * 0.08,
                  ),
                  right: BorderSide(
                    color: tokens.gridLineStrong.withValues(alpha: 0.55),
                    width: size * 0.08,
                  ),
                  bottom: BorderSide(
                    color: tokens.gridLineStrong.withValues(alpha: 0.55),
                    width: size * 0.08,
                  ),
                ),
        ),
        child: Center(
          // Once the game is lost every mine shows, which is what the board
          // is still visible under the overlay for — a player wants to see
          // where they actually were.
          child: detonated ||
                  ((revealed || state.lost) && state.mines[index] && !flagged)
              ? CustomPaint(
                  size: Size.square(size * 0.62),
                  painter: _MinePainter(
                    color: detonated ? tokens.error : tokens.textPrimary,
                  ),
                )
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
