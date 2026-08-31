import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../shell/app.dart';
import '../../shell/theme/tokens.dart';
import 'othello_board.dart';
import 'othello_colours.dart';
import 'othello_module.dart';

enum OthelloMode { pass, ai }

/// A sitting of Othello: one board, a running tally, and — against the computer
/// — a difficulty [aiLevel]. A full-screen route the lobby pushes; it owns its
/// own app bar and win/lose/draw panel, and runs the computer in a background
/// isolate so the deep levels never freeze the board.
class OthelloMatch extends StatefulWidget {
  final OthelloModule module;
  final OthelloMode mode;
  final int aiLevel;

  /// A saved match to resume (board, scores, whose turn), from
  /// [OthelloModule.loadSavedMatch]. Null starts a fresh sitting.
  final Map<String, dynamic>? resumeState;

  /// Tests set this true to run the search inline instead of a real isolate.
  static bool debugSyncThink = false;

  const OthelloMatch({
    super.key,
    required this.module,
    required this.mode,
    this.aiLevel = 1,
    this.resumeState,
  });

  @override
  State<OthelloMatch> createState() => _OthelloMatchState();
}

class _OthelloMatchState extends State<OthelloMatch>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _flipDuration = Duration(milliseconds: 330);
  static const Duration _thinkPause = Duration(milliseconds: 450);

  /// Slot 1 is "you" / "Player 1" (the [OthelloModule.discOne] colour); slot 2
  /// is the opponent. In a computer game slot 2 is the computer.
  static const int _slotHuman = 1;
  static const int _slotOpp = 2;

  late OthelloState _state;
  late AnimationController _flipCtrl;

  OthelloAnim? _anim;
  bool _busy = false;
  bool _thinking = false;
  bool _levelJustCleared = false;

  /// Which slot plays Dark (moves first) this round; alternates each round so
  /// neither the human nor a given colour always gets the first move.
  int _darkSlot = _slotHuman;

  int _winsOne = 0;
  int _winsTwo = 0;

  late String _feltName;
  late String _discOneName;
  late String _discTwoName;

  OthelloModule get _module => widget.module;

  @override
  void initState() {
    super.initState();
    _feltName =
        _module.shell.settingValue<String>(_module.id, OthelloModule.feltColour);
    _discOneName =
        _module.shell.settingValue<String>(_module.id, OthelloModule.discOne);
    _discTwoName =
        _module.shell.settingValue<String>(_module.id, OthelloModule.discTwo);

    _flipCtrl = AnimationController(vsync: this, duration: _flipDuration)
      ..addListener(() {
        if (_anim != null) {
          setState(() => _anim = OthelloAnim(
                placed: _anim!.placed,
                flipped: _anim!.flipped,
                mover: _anim!.mover,
                t: _flipCtrl.value,
              ));
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _endAnim();
      });

    final resume = widget.resumeState;
    if (resume != null) {
      _state = OthelloState.fromJson(
        (resume['state'] as Map).cast<String, dynamic>(),
      );
      _darkSlot = resume['dark'] as int? ?? _slotHuman;
      _winsOne = resume['w1'] as int? ?? 0;
      _winsTwo = resume['w2'] as int? ?? 0;
    } else {
      _state = OthelloState.fresh();
    }

    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartComputer());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flipCtrl.dispose();
    super.dispose();
  }

  /// Save (or clear) the sitting whenever the app is backgrounded, so leaving
  /// never loses a game in progress. Saving also happens after every move.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _persist();
  }

  void _persist() {
    if (!mounted) return;
    if (_state.isPlaying) {
      _module.saveMatch(jsonEncode({
        'v': 1,
        'mode': widget.mode.index,
        'ai': widget.aiLevel,
        'dark': _darkSlot,
        'w1': _winsOne,
        'w2': _winsTwo,
        'state': _state.toJson(),
      }));
    } else {
      _module.clearSavedMatch();
    }
  }

  bool get _reduced => MediaQuery.of(context).disableAnimations;

  // -------------------------------------------------------- slot / colour map

  int get _lightSlot => _darkSlot == _slotHuman ? _slotOpp : _slotHuman;
  int _roleOfSlot(int slot) => slot == _darkSlot ? oDark : oLight;
  int _slotOfRole(int role) => role == oDark ? _darkSlot : _lightSlot;

  Color _colorOfSlot(int slot) => slot == _slotHuman
      ? OthelloModule.discColourByName(_discOneName).color
      : OthelloModule.discColourByName(_discTwoName).color;

  Color get _darkColor => _colorOfSlot(_darkSlot);
  Color get _lightColor => _colorOfSlot(_lightSlot);
  Color _colorOfRole(int role) =>
      role == oDark ? _darkColor : _lightColor;

  bool get _isHumanTurn =>
      widget.mode == OthelloMode.pass ||
      _slotOfRole(_state.current) == _slotHuman;

  bool get _interactive =>
      !_busy && !_thinking && _state.isPlaying && _isHumanTurn;

  // ------------------------------------------------------------- move flow

  void _onTap(int index) {
    if (!_interactive) return;
    if (!_state.isLegal(index)) return;
    _play(index);
  }

  void _play(int index) {
    final flips = OthelloState.flipsFor(_state.cells, index, _state.current);
    if (flips.isEmpty) return;
    final mover = _state.current;
    _state.play(index);
    if (ServicesScope.of(context).settings.haptics) {
      HapticFeedback.selectionClick();
    }
    if (_reduced) {
      setState(() {});
      _afterMove();
      return;
    }
    setState(() {
      _busy = true;
      _anim = OthelloAnim(
        placed: index,
        flipped: flips.toSet(),
        mover: mover,
        t: 0,
      );
    });
    _flipCtrl.forward(from: 0);
  }

  void _endAnim() {
    setState(() {
      _anim = null;
      _busy = false;
    });
    _afterMove();
  }

  void _afterMove() {
    if (_state.opponentPassed && _state.isPlaying) _announcePass();
    // Persist after every move (clears itself once the game is over).
    _persist();
    if (_state.isOver) {
      _onGameOver();
      return;
    }
    _maybeStartComputer();
  }

  void _announcePass() {
    // The skipped side is the one who did NOT just move (the turn stayed put).
    final skipped = _slotOfRole(oOther(_state.current));
    final who = widget.mode == OthelloMode.ai
        ? (skipped == _slotHuman ? 'You have' : 'The computer has')
        : '${_playerName(skipped)} has';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$who no move — turn skipped.'),
        duration: const Duration(milliseconds: 1600),
      ));
  }

  Future<int> _think(Map<String, dynamic> args) =>
      OthelloMatch.debugSyncThink
          ? Future<int>.value(othelloBestMove(args))
          : compute(othelloBestMove, args);

  Future<void> _maybeStartComputer() async {
    if (!mounted || widget.mode != OthelloMode.ai) return;
    if (!_state.isPlaying || _slotOfRole(_state.current) != _slotOpp) return;
    setState(() => _thinking = true);
    final tuning = OthelloModule.tuningFor(widget.aiLevel);
    final args = <String, dynamic>{
      'cells': List<int>.of(_state.cells),
      'current': _state.current,
      'depth': tuning.depth,
      'blunder': tuning.blunder,
      'seed': DateTime.now().microsecondsSinceEpoch & 0x7fffffff,
    };
    final started = DateTime.now();
    final move = await _think(args);
    final rest = _thinkPause - DateTime.now().difference(started);
    if (rest > Duration.zero) await Future<void>.delayed(rest);
    if (!mounted ||
        !_state.isPlaying ||
        _slotOfRole(_state.current) != _slotOpp) {
      return;
    }
    setState(() => _thinking = false);
    _play(move);
  }

  void _onGameOver() {
    final winnerRole = _state.winner;
    if (ServicesScope.of(context).settings.haptics) {
      HapticFeedback.mediumImpact();
    }
    final winnerSlot = winnerRole == null ? null : _slotOfRole(winnerRole);
    if (widget.mode == OthelloMode.ai &&
        winnerSlot == _slotHuman &&
        !_module.isLevelCleared(widget.aiLevel)) {
      _levelJustCleared = true;
      _module.markLevelCleared(widget.aiLevel);
    }
    setState(() {
      if (winnerSlot == _slotHuman) {
        _winsOne++;
      } else if (winnerSlot == _slotOpp) {
        _winsTwo++;
      }
    });
  }

  void _playAgain() {
    _flipCtrl.stop();
    setState(() {
      _darkSlot = _lightSlot; // alternate who moves first
      _state = OthelloState.fresh();
      _anim = null;
      _busy = false;
      _thinking = false;
      _levelJustCleared = false;
    });
    _maybeStartComputer();
  }

  void _nextLevel() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OthelloMatch(
          module: _module,
          mode: OthelloMode.ai,
          aiLevel: widget.aiLevel + 1,
        ),
      ),
    );
  }

  // -------------------------------------------------------------- labels

  String _playerName(int slot) {
    if (widget.mode == OthelloMode.ai) {
      return slot == _slotHuman ? 'You' : 'Computer';
    }
    return slot == _slotHuman ? _discOneName : _discTwoName;
  }

  String get _title => widget.mode == OthelloMode.ai
      ? '${OthelloModule.levelName(widget.aiLevel)} · Level ${widget.aiLevel}'
      : 'Two players';

  Color _inkOn(Color c) =>
      HSLColor.fromColor(c).lightness > 0.6 ? Colors.black : Colors.white;

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final id = GameIdentities.byId(_module.id);
    final showHints =
        _isHumanTurn && !_busy && !_thinking && _state.isPlaying;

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
                padding: const EdgeInsets.symmetric(
                    horizontal: Space.sm, vertical: Space.sm),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: OthelloBoard(
                      state: _state,
                      feltColor:
                          OthelloModule.feltColourByName(_feltName).color,
                      darkColor: _darkColor,
                      lightColor: _lightColor,
                      interactive: _interactive,
                      showHints: showHints,
                      anim: _anim,
                      onTap: _onTap,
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
          _scoreChip(t, _slotHuman),
          _scoreChip(t, _slotOpp),
        ],
      ),
    );
  }

  Widget _scoreChip(PuzzleTokens t, int slot) {
    final role = _roleOfSlot(slot);
    final discs = _state.count(role);
    final wins = slot == _slotHuman ? _winsOne : _winsTwo;
    final active = _state.isPlaying && _state.current == role;
    final coin = _colorOfSlot(slot);
    final activeBg = Color.alphaBlend(
      coin.withValues(alpha: 0.18),
      t.surfaceRaised,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 4),
      decoration: BoxDecoration(
        color: active ? activeBg : Colors.transparent,
        borderRadius: Radii.chromePillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _swatch(coin, 18),
          const SizedBox(width: Space.sm),
          Text(
            '${_playerName(slot)}  $discs',
            style: Type.tileNumber.copyWith(
              color: active ? t.textPrimary : t.textSecondary,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          if (wins > 0)
            Padding(
              padding: const EdgeInsets.only(left: Space.xs),
              child: Text('($wins)',
                  style: Type.statLabel.copyWith(color: t.textSecondary)),
            ),
        ],
      ),
    );
  }

  Widget _bottomPanel(PuzzleTokens t) {
    final panel = _state.isOver ? _resultPanel(t) : _turnPanel(t);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.md),
      child: SizedBox(height: 96, child: Center(child: panel)),
    );
  }

  Widget _turnPanel(PuzzleTokens t) {
    final role = _state.current;
    final coin = _colorOfRole(role);
    final ink = _inkOn(coin);
    final thinking = _thinking || (_busy && !_isHumanTurn);
    final label = widget.mode == OthelloMode.ai
        ? (_isHumanTurn ? 'Your turn' : 'Computer’s turn')
        : '${_playerName(_slotOfRole(role))}’s turn';
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.sm),
      decoration: BoxDecoration(color: coin, borderRadius: Radii.chromePillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _swatch(coin, 22, ring: ink),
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

  Widget _resultPanel(PuzzleTokens t) {
    final winnerRole = _state.winner;
    final winnerSlot = winnerRole == null ? null : _slotOfRole(winnerRole);
    final String headline;
    if (winnerSlot == null) {
      headline = 'It’s a draw';
    } else if (widget.mode == OthelloMode.ai) {
      headline = winnerSlot == _slotHuman ? 'You win!' : 'Computer wins';
    } else {
      headline = '${_playerName(winnerSlot)} wins!';
    }
    final hasNext = widget.mode == OthelloMode.ai &&
        winnerSlot == _slotHuman &&
        widget.aiLevel < OthelloModule.levelCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(headline, style: Type.tileTitle.copyWith(color: t.textPrimary)),
        const SizedBox(height: Space.xs),
        Text(
          '${_playerName(_slotHuman)} ${_state.count(_roleOfSlot(_slotHuman))}'
          '  –  '
          '${_state.count(_roleOfSlot(_slotOpp))} ${_playerName(_slotOpp)}',
          style: Type.statLabel.copyWith(color: t.textSecondary),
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
              FilledButton(onPressed: _nextLevel, child: const Text('Next level')),
            ],
          ],
        ),
      ],
    );
  }

  Widget _swatch(Color color, double size, {Color? ring}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          // A darker rim so a pale disc (Ivory) reads as a token on light
          // surfaces — the score chip sits on the near-white surface.
          border: Border.all(
            color: ring ?? Color.alphaBlend(const Color(0x59000000), color),
            width: size * 0.09,
          ),
        ),
      );

  Future<void> _openColours() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: OthelloColourPicker(
            module: _module,
            aiLabels: widget.mode == OthelloMode.ai,
            onChanged: () => setState(() {
              _feltName = _module.shell
                  .settingValue<String>(_module.id, OthelloModule.feltColour);
              _discOneName = _module.shell
                  .settingValue<String>(_module.id, OthelloModule.discOne);
              _discTwoName = _module.shell
                  .settingValue<String>(_module.id, OthelloModule.discTwo);
            }),
          ),
        ),
      ),
    );
  }
}
