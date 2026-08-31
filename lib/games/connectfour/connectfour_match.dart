import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../shell/app.dart';
import '../../shell/theme/tokens.dart';
import 'connectfour_board.dart';
import 'connectfour_colours.dart';
import 'connectfour_module.dart';

/// Who the second player is.
enum C4Mode { pass, ai }

/// A single sitting of Connect Four: one board, a running tally across rounds,
/// and — against the computer — a difficulty [aiLevel].
///
/// This is a full-screen route the lobby pushes; it does NOT go through the
/// shell's `PlayScreen`, so it owns its own app bar, its own win/lose/draw
/// panel, and its own (untimed) chrome.
class ConnectFourMatch extends StatefulWidget {
  final ConnectFourModule module;
  final C4Mode mode;

  /// 1..[ConnectFourModule.levelCount], only meaningful in [C4Mode.ai].
  final int aiLevel;

  /// A saved match to resume (board, scores, whose turn), from
  /// [ConnectFourModule.loadSavedMatch]. Null starts a fresh sitting.
  final Map<String, dynamic>? resumeState;

  /// Tests set this true to run the search inline instead of spawning a real
  /// isolate, which never completes inside a widget test's fake-async zone.
  static bool debugSyncThink = false;

  const ConnectFourMatch({
    super.key,
    required this.module,
    required this.mode,
    this.aiLevel = 1,
    this.resumeState,
  });

  @override
  State<ConnectFourMatch> createState() => _ConnectFourMatchState();
}

class _ConnectFourMatchState extends State<ConnectFourMatch>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _dropDuration = Duration(milliseconds: 340);
  static const Duration _thinkPause = Duration(milliseconds: 450);

  /// The human is always board-player 1 in a computer game, so their chosen
  /// coin colour stays theirs whoever moves first.
  static const int _human = 1;
  static const int _computer = 2;

  late ConnectFourState _state;
  late AnimationController _dropCtrl;
  late AnimationController _winCtrl;

  C4Drop? _drop;
  bool _busy = false; // a disc is falling
  bool _thinking = false; // the computer is choosing
  bool _levelJustCleared = false;
  int _startingPlayer = 1;

  int _winsOne = 0;
  int _winsTwo = 0;
  int _draws = 0;

  late String _boardName;
  late String _coinOneName;
  late String _coinTwoName;

  ConnectFourModule get _module => widget.module;

  @override
  void initState() {
    super.initState();
    _boardName = _module.shell
        .settingValue<String>(_module.id, ConnectFourModule.boardColour);
    _coinOneName =
        _module.shell.settingValue<String>(_module.id, ConnectFourModule.coinOne);
    _coinTwoName =
        _module.shell.settingValue<String>(_module.id, ConnectFourModule.coinTwo);

    _dropCtrl = AnimationController(vsync: this, duration: _dropDuration)
      ..addListener(() {
        if (_drop != null) {
          setState(() => _drop = C4Drop(
                col: _drop!.col,
                row: _drop!.row,
                player: _drop!.player,
                t: _dropCtrl.value,
              ));
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && _drop != null) {
          _commitDrop(_drop!.col);
        }
      });
    _winCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addListener(() => setState(() {}));

    final resume = widget.resumeState;
    if (resume != null) {
      _state = ConnectFourState.fromJson(
        (resume['state'] as Map).cast<String, dynamic>(),
      );
      _startingPlayer = resume['starting'] as int? ?? 1;
      _winsOne = resume['w1'] as int? ?? 0;
      _winsTwo = resume['w2'] as int? ?? 0;
      _draws = resume['draws'] as int? ?? 0;
    } else {
      _state = ConnectFourState.fresh(first: _startingPlayer);
    }

    WidgetsBinding.instance.addObserver(this);
    // A resumed game may be waiting on the computer's move; a fresh AI game may
    // have the computer moving first. Either way, kick it off after first paint.
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartComputer());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dropCtrl.dispose();
    _winCtrl.dispose();
    super.dispose();
  }

  /// Save (or clear) the sitting whenever the app is backgrounded, so leaving —
  /// switching apps, locking the phone, being killed — never loses a game in
  /// progress. Saving also happens after every move, so this is belt-and-braces.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _persist();
  }

  /// Writes the current sitting to the module's saved-match slot while a game is
  /// in progress, and clears it once the game is over (nothing to resume).
  void _persist() {
    if (!mounted) return;
    if (_state.isPlaying) {
      _module.saveMatch(jsonEncode({
        'v': 1,
        'mode': widget.mode.index,
        'ai': widget.aiLevel,
        'starting': _startingPlayer,
        'w1': _winsOne,
        'w2': _winsTwo,
        'draws': _draws,
        'state': _state.toJson(),
      }));
    } else {
      _module.clearSavedMatch();
    }
  }

  bool get _reduced => MediaQuery.of(context).disableAnimations;

  Color get _boardColor =>
      ConnectFourModule.boardColourByName(_boardName).color;
  Color get _coinOneColor =>
      ConnectFourModule.coinColourByName(_coinOneName).color;
  Color get _coinTwoColor =>
      ConnectFourModule.coinColourByName(_coinTwoName).color;

  Color _coinColorFor(int player) =>
      player == 1 ? _coinOneColor : _coinTwoColor;

  bool get _humanToMove =>
      widget.mode == C4Mode.pass || _state.current == _human;

  bool get _interactive =>
      !_busy && !_thinking && _state.isPlaying && _humanToMove;

  // ------------------------------------------------------------ move flow

  void _onColumnTap(int col) {
    if (!_interactive) return;
    _beginDrop(col);
  }

  void _beginDrop(int col) {
    final row = _state.landingRow(col);
    if (row == null) return;
    final player = _state.current;
    if (_reduced) {
      _commitDrop(col);
      return;
    }
    setState(() {
      _busy = true;
      _drop = C4Drop(col: col, row: row, player: player, t: 0);
    });
    _dropCtrl.forward(from: 0);
  }

  void _commitDrop(int col) {
    _state.drop(col);
    if (ServicesScope.of(context).settings.haptics) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _drop = null;
      _busy = false;
    });
    _afterMove();
  }

  void _afterMove() {
    // Persist after every move (clears itself once the game is over), so the
    // saved state is always the latest position even if the phone is killed.
    _persist();
    if (_state.isOver) {
      _onGameOver();
      return;
    }
    _maybeStartComputer();
  }

  Future<int> _think(Map<String, dynamic> args) =>
      ConnectFourMatch.debugSyncThink
          ? Future<int>.value(connectFourBestColumn(args))
          : compute(connectFourBestColumn, args);

  Future<void> _maybeStartComputer() async {
    if (!mounted) return;
    if (widget.mode != C4Mode.ai) return;
    if (!_state.isPlaying || _state.current != _computer) return;
    setState(() => _thinking = true);
    final tuning = ConnectFourModule.tuningFor(widget.aiLevel);
    final args = <String, dynamic>{
      'cells': List<int>.of(_state.cells),
      'current': _state.current,
      'moves': _state.moveCount,
      'depth': tuning.depth,
      'blunder': tuning.blunder,
      // A fresh seed per move, so games vary; DateTime is fine in app code.
      'seed': DateTime.now().microsecondsSinceEpoch & 0x7fffffff,
    };
    // The heavy levels run in a background isolate so the board never freezes.
    final started = DateTime.now();
    final col = await _think(args);
    // Hold a minimum beat so the move never feels instant, even at low levels.
    final rest = _thinkPause - DateTime.now().difference(started);
    if (rest > Duration.zero) await Future<void>.delayed(rest);
    if (!mounted || !_state.isPlaying || _state.current != _computer) return;
    setState(() => _thinking = false);
    _beginDrop(col);
  }

  void _onGameOver() {
    final winner = _state.winner;
    if (ServicesScope.of(context).settings.haptics) {
      HapticFeedback.mediumImpact();
    }
    if (widget.mode == C4Mode.ai &&
        winner == _human &&
        !_module.isLevelCleared(widget.aiLevel)) {
      _levelJustCleared = true;
      _module.markLevelCleared(widget.aiLevel);
    }
    setState(() {
      if (winner == 1) {
        _winsOne++;
      } else if (winner == 2) {
        _winsTwo++;
      } else {
        _draws++;
      }
    });
    if (!_reduced && winner != null) _winCtrl.repeat(reverse: true);
  }

  void _playAgain() {
    _winCtrl.stop();
    _dropCtrl.stop();
    setState(() {
      _startingPlayer = c4Other(_startingPlayer);
      _state = ConnectFourState.fresh(first: _startingPlayer);
      _drop = null;
      _busy = false;
      _thinking = false;
      _levelJustCleared = false;
    });
    _maybeStartComputer();
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConnectFourMatch(
          module: _module,
          mode: C4Mode.ai,
          aiLevel: widget.aiLevel + 1,
        ),
      ),
    );
  }

  // -------------------------------------------------------------- labels

  String _playerName(int player) {
    if (widget.mode == C4Mode.ai) return player == _human ? 'You' : 'Computer';
    return player == 1 ? _coinOneName : _coinTwoName;
  }

  String get _title => widget.mode == C4Mode.ai
      ? '${ConnectFourModule.levelName(widget.aiLevel)} · Level ${widget.aiLevel}'
      : 'Two players';

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final id = GameIdentities.byId(_module.id);

    return Scaffold(
      backgroundColor: t.surface,
      appBar: AppBar(
        backgroundColor: id.field,
        foregroundColor: id.onField,
        title: Text(_title, style: Type.tileTitle.copyWith(color: id.onField)),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Colours',
            onPressed: _openColours,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _scoreBar(t),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: kC4Cols / kC4Rows,
                    child: ConnectFourBoard(
                      state: _state,
                      boardColor: _boardColor,
                      coinOne: _coinOneColor,
                      coinTwo: _coinTwoColor,
                      interactive: _interactive,
                      previewColor: _interactive
                          ? _coinColorFor(_state.current)
                          : null,
                      drop: _drop,
                      winPulse: _winCtrl.value,
                      onColumnTap: _onColumnTap,
                    ),
                  ),
                ),
              ),
            ),
            _bottomPanel(t),
          ],
        ),
      ),
    );
  }

  Widget _scoreBar(PuzzleTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.sm, Space.md, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _scoreChip(t, 1, _winsOne),
          if (_draws > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: Text('$_draws ${_draws == 1 ? 'draw' : 'draws'}',
                  style: Type.statLabel.copyWith(color: t.textSecondary)),
            ),
          _scoreChip(t, 2, _winsTwo),
        ],
      ),
    );
  }

  Widget _scoreChip(PuzzleTokens t, int player, int wins) {
    // The player to move is lifted onto a faint pill, so whose-turn also reads
    // at the top of the screen and the score strip is not a stranded label.
    final active = _state.isPlaying && _state.current == player;
    // Tint the active pill with the mover's coin colour so it reads in either
    // theme — a plain raised-surface pill was near-invisible on the dark ground.
    final activeBg = Color.alphaBlend(
      _coinColorFor(player).withValues(alpha: 0.18),
      t.surfaceRaised,
    );
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 4),
      decoration: BoxDecoration(
        color: active ? activeBg : Colors.transparent,
        borderRadius: Radii.chromePillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _coinSwatch(_coinColorFor(player), 18),
          const SizedBox(width: Space.sm),
          Text(
            '${_playerName(player)}  $wins',
            style: Type.tileNumber.copyWith(
              color: active ? t.textPrimary : t.textSecondary,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomPanel(PuzzleTokens t) {
    final panel = _state.isOver ? _resultPanel(t) : _turnPanel(t);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
      child: SizedBox(height: 108, child: Center(child: panel)),
    );
  }

  Widget _turnPanel(PuzzleTokens t) {
    final current = _state.current;
    final coin = _coinColorFor(current);
    final ink = _inkOn(coin);
    final thinking = widget.mode == C4Mode.ai &&
        current == _computer &&
        (_thinking || _busy);
    final label = widget.mode == C4Mode.ai
        ? (current == _human ? 'Your turn' : 'Computer’s turn')
        : '${_playerName(current)}’s turn';
    // A filled pill in the mover's coin colour, with a drop chevron — the clear
    // "whose turn, which way the coin falls" cue the top apps all carry.
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: Space.lg, vertical: Space.sm),
      decoration: BoxDecoration(
        color: coin,
        borderRadius: Radii.chromePillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.keyboard_arrow_down_rounded, color: ink),
          const SizedBox(width: Space.sm),
          Text(label, style: Type.tileTitle.copyWith(color: ink)),
          if (thinking) ...[
            const SizedBox(width: Space.md),
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation(ink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Black or white, whichever reads on [c]. Coin colours run from dark red to
  /// pale ivory, so the ink on the turn pill cannot be fixed.
  Color _inkOn(Color c) =>
      HSLColor.fromColor(c).lightness > 0.6 ? Colors.black : Colors.white;

  Widget _resultPanel(PuzzleTokens t) {
    final winner = _state.winner;
    final String headline;
    if (winner == null) {
      headline = 'It’s a draw';
    } else if (widget.mode == C4Mode.ai) {
      headline = winner == _human ? 'You win!' : 'Computer wins';
    } else {
      headline = '${_playerName(winner)} wins!';
    }
    final hasNext = widget.mode == C4Mode.ai &&
        winner == _human &&
        widget.aiLevel < ConnectFourModule.levelCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (winner != null) ...[
              _coinSwatch(_coinColorFor(winner), 26),
              const SizedBox(width: Space.md),
            ],
            Text(headline,
                style: Type.tileTitle.copyWith(color: t.textPrimary)),
          ],
        ),
        if (_levelJustCleared && hasNext)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text('Level ${widget.aiLevel + 1} unlocked',
                style: Type.statLabel.copyWith(color: t.success)),
          ),
        const SizedBox(height: Space.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _playAgain,
              child: const Text('Play again'),
            ),
            if (hasNext) ...[
              const SizedBox(width: Space.sm),
              FilledButton(
                onPressed: _nextLevel,
                child: const Text('Next level'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _coinSwatch(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          // A darker rim so a pale coin (Gold, Silver) reads on the light score
          // strip.
          border: Border.all(
            color: Color.alphaBlend(const Color(0x59000000), color),
            width: size * 0.09,
          ),
        ),
      );

  // ------------------------------------------------------------- colours

  Future<void> _openColours() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: ConnectFourColourPicker(
            module: _module,
            aiLabels: widget.mode == C4Mode.ai,
            // Pull the new colours back into the live board behind the sheet.
            onChanged: () => setState(() {
              _boardName = _module.shell.settingValue<String>(
                  _module.id, ConnectFourModule.boardColour);
              _coinOneName = _module.shell
                  .settingValue<String>(_module.id, ConnectFourModule.coinOne);
              _coinTwoName = _module.shell
                  .settingValue<String>(_module.id, ConnectFourModule.coinTwo);
            }),
          ),
        ),
      ),
    );
  }
}
