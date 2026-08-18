import 'package:flutter/material.dart';

import 'widgets/game_settings_sheet.dart';
import 'widgets/how_to_play.dart';

import '../app.dart';
import '../hints/hint_service.dart';
import '../registry/game_module.dart';
import '../scoring/run_record.dart';
import '../session/game_controller.dart';
import '../theme/tokens.dart';
import 'widgets/celebration.dart';
import 'widgets/indicators.dart';

/// §11.5. The shell supplies back, timer, pause, hint and the per-game action
/// slot; the module renders only the board.
class PlayScreen extends StatefulWidget {
  final GameModule module;
  final GameSession session;

  /// Ladder games only; free-play sessions have no par.
  final Duration? par;

  const PlayScreen({
    super.key,
    required this.module,
    required this.session,
    this.par,
  });

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  GameController? _controller;
  AppLifecycleListener? _lifecycle;
  bool _recorded = false;
  RunRecord? _run;
  int _stars = 0;

  /// Wraps the module's board so the celebration can lift a bitmap of the
  /// finished puzzle off it and hand it back as the trophy (§4.13).
  final GlobalKey _boardKey = GlobalKey();
  BoardTrophy? _trophy;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;

    final services = ServicesScope.of(context);
    _controller = GameController(
      module: widget.module,
      session: widget.session,
      repository: services.sessions,
    )..addListener(_onTick);

    // §6: the app will be killed mid-puzzle constantly. Every away path stops
    // the clock and flushes (so the timer does not keep running in the
    // background, inflating elapsed and costing stars); every return path
    // restarts it unless the player had paused by hand.
    _lifecycle = AppLifecycleListener(
      onInactive: () => _controller?.onBackground(),
      onHide: () => _controller?.onBackground(),
      onPause: () => _controller?.onBackground(),
      onDetach: () => _controller?.onBackground(),
      onResume: () => _controller?.onForeground(),
      onShow: () => _controller?.onForeground(),
      onRestart: () => _controller?.onForeground(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    _trophy?.dispose();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    setState(() {});
    if (widget.session.isComplete && !_recorded) {
      _recorded = true;
      _finish();
    }
  }

  Future<void> _finish() async {
    final services = ServicesScope.of(context);
    _controller?.complete();

    if (widget.module is LadderModule && widget.session.isLadder) {
      final outcome = await services.scores.completeLevel(
        module: widget.module as LadderModule,
        session: widget.session,
      );
      _run = outcome.run;
      _stars = outcome.stars;
    } else {
      // Free play (Jigsaw): no run record supersedes the session row.
      // GameController refuses to write a completed session and only the ladder
      // path above deletes the row, so without this a finished puzzle lingers
      // in the gallery as "in progress" and reopens with its last piece missing
      // (restore forces isComplete back to false). Release its files and drop
      // the row so "finished" is represented the only way free play can.
      await widget.module.disposeSessionResources(widget.session);
      await services.sessions.delete(widget.session.sessionId);
    }
    if (!mounted) return;
    // No haptic here: the celebration owns the beat now, and firing one on
    // completion as well made four in the first second. §3.4's cadence is
    // light-light-medium across the three stars and nothing before it.
    await _showCompletion();
  }

  /// The last level of a tier earns the bigger burst (§4.25). Cheap effect for
  /// the common case and an expensive one for the rare case is the structural
  /// half of anti-fatigue; tuning any single animation is the other, smaller
  /// half.
  bool get _isMilestone {
    final module = widget.module;
    final session = widget.session;
    if (module is! LadderModule || !session.isLadder) return false;
    return session.levelIndex! == module.tierById(session.tier!).levelCount - 1;
  }

  /// One short line of earned praise, every clause a local fact about this run
  /// (§4.21). The headline carries the emotion, this carries the reason.
  String get _accolade {
    final s = widget.session;
    final par = widget.par;
    if (_run != null && _stars >= 3) return 'A perfect run.';
    if (s.mistakes == 0 && s.hintsUsed == 0) return 'Not one mistake.';
    if (par != null && s.elapsed < par) return 'Well under par.';
    if (s.mistakes == 0) return 'Not one mistake.';
    return 'Nicely done.';
  }

  /// Drops the board's cursor, so what the trophy hands back is the finished
  /// puzzle and not a puzzle with somebody's caret still parked in it.
  ///
  /// This is not tidying, it is a missing digit. Sudoku draws the selected cell
  /// as a solid accent block and inverts its glyph to `surface`, which is the
  /// one ink guaranteed to clear 4.5:1 on that block in both themes — and the
  /// cell the last digit went into is still the selected cell at the instant
  /// the puzzle completes. The celebration lifts its bitmap from that frame, so
  /// r9c8 of the finished grid came back as `#FFFFFF` on the white card in
  /// light theme (literally absent) and `#121212` on the `#16161A` board in
  /// dark (1.03:1, a ghost). Eighty of the eighty-one digits the card exists to
  /// give back (§4.14) were there and the eighty-first was not. With the cursor
  /// gone that glyph falls through to the given/entered branch with the rest of
  /// them, and the peer wash and same-digit tint — both of them play state, not
  /// puzzle — leave the trophy with it.
  ///
  /// Reached dynamically because `boardState` is deliberately opaque to the
  /// shell: §2 makes the registry the only seam between the two, and a shell
  /// that imports `SudokuState` to reach one field would be a worse defect than
  /// the one being fixed here. Three of the seven board states carry a nullable
  /// `selected` (Sudoku, Kakuro, Cryptogram); the other four have no cursor and
  /// this must stay a silent no-op on them rather than throwing into the middle
  /// of a completion flow.
  void _clearBoardCursor() {
    final dynamic board = widget.session.boardState;
    try {
      if (board.selected == null) return;
      board.selected = null;
    } on NoSuchMethodError {
      return; // no cursor on this board
    } on TypeError {
      return; // a cursor that cannot be absent
    }
    // Rebuilds the board with the selection gone. Safe this late: `complete()`
    // has already run, and `GameController.flush` returns early on a finished
    // session, so this cannot resurrect the session row the run record is about
    // to supersede.
    widget.session.markChanged();
  }

  Future<void> _showCompletion() async {
    final services = ServicesScope.of(context);
    final module = widget.module;
    final session = widget.session;
    final isLadder = module is LadderModule && session.isLadder;

    // Lifted before the celebration is pushed, while the board is unarguably
    // the thing on screen. Best effort: a null trophy drops the card and
    // nothing else (see BoardTrophy.capture).
    //
    // The cursor goes first and the capture then waits for the board to stop
    // moving, so the bitmap is of a still, finished puzzle. That wait is also
    // §3.3's pre-beat made literal: the last digit lands, the board goes quiet,
    // and only then does the world change colour.
    _clearBoardCursor();
    final trophy = await BoardTrophy.capture(
      boundaryKey: _boardKey,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    // dispose() has already run if we came back unmounted, so this image would
    // never be released by it.
    if (!mounted) {
      trophy?.dispose();
      return;
    }
    _trophy = trophy;

    final action = await Navigator.of(context).push<CompletionAction>(
      PageRouteBuilder<CompletionAction>(
        // Not a dialog on a dimmed scaffold (§4.11): the route is transparent
        // so the board is still there underneath, and the surface's own clock
        // floods the field over it.
        //
        // It also has to STAY transparent. An opaque route moves everything
        // below it offstage, and five module tests read board state through
        // `find.byType` after the puzzle is finished — which skips offstage
        // widgets and would fail with the celebration on screen.
        opaque: false,
        barrierDismissible: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Motion.exit,
        transitionsBuilder: (context, animation, secondary, child) =>
            FadeTransition(
          opacity: animation.drive(CurveTween(curve: Motion.exitC)),
          child: child,
        ),
        pageBuilder: (routeContext, _, _) {
          void close(CompletionAction a) =>
              Navigator.of(routeContext).pop(a);
          return CelebrationSurface(
            identity: GameIdentities.byId(module.id),
            trophy: _trophy,
            headline: 'Solved',
            accolade: _accolade,
            stars: _run == null ? null : _stars,
            elapsed: session.elapsed,
            par: widget.par,
            mistakes: session.mistakes,
            // A permanent "Hints 0" on a build where hints are off by default
            // is noise, and §4.21 is content with two stat lines.
            hintsUsed: services.hints.enabled ? session.hintsUsed : null,
            milestone: _isMilestone,
            haptics: services.settings.haptics,
            primaryLabel: isLadder ? 'Next level' : 'Done',
            onPrimary: () => close(
              isLadder ? CompletionAction.next : CompletionAction.back,
            ),
            // Free play has no next level and nothing meaningful to replay,
            // so it gets the primary control on its own rather than two
            // buttons that both mean "leave".
            onReplay:
                isLadder ? () => close(CompletionAction.replay) : null,
            onBack: isLadder ? () => close(CompletionAction.back) : null,
          );
        },
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(action ?? CompletionAction.back);
  }

  Future<void> _useHint() async {
    final services = ServicesScope.of(context);
    final result = services.hints.use(widget.module, widget.session);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result?.description ?? 'No hint available right now'),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _skip() async {
    final services = ServicesScope.of(context);
    final module = widget.module;
    if (module is! LadderModule || !widget.session.isLadder) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Skip this level?'),
        content: const Text(
          'It stays replayable, and counts at half weight toward unlocking '
          'the next tier. Finish it later and it counts in full.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _recorded = true;
    await services.scores.skipLevel(
      module: module,
      tier: widget.session.tier!,
      levelIndex: widget.session.levelIndex!,
      elapsed: widget.session.elapsed,
      sessionId: widget.session.sessionId,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final services = ServicesScope.of(context);
    final controller = _controller;
    final session = widget.session;
    final isLadder = widget.module is LadderModule && session.isLadder;

    // On a phone the app bar carries a timer, undo, a mode toggle, pause and an
    // overflow, which squeezed "Sudoku · Easy 1" down to "Sud…" — hiding the
    // only part that says which level you are on. Drop the game name when
    // space is tight; the board makes it obvious anyway.
    final narrow = MediaQuery.sizeOf(context).width < 480;
    final canPause = widget.module.showsTimer;
    final levelLabel = isLadder
        ? '${(widget.module as LadderModule).tierById(session.tier!).label} '
            '${session.levelIndex! + 1}'
        : '';
    final title = isLadder
        ? (narrow ? levelLabel : '${widget.module.displayName} · $levelLabel')
        : widget.module.displayName;

    // Dropping the game name was not enough. At 375 the three module actions
    // and the overflow still take 48 dp each, and with the timer beside them
    // the title was left about 37 dp — "Easy 1" arrived as "Eas…". Everything
    // trailing is tightened to the 44 dp floor instead, which buys roughly
    // 40 dp back without a single control leaving the bar.
    final compactActions = IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size.square(Space.touchTarget),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) => _controller?.flush(),
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: IconButtonTheme(
            data: narrow ? compactActions : const IconButtonThemeData(),
            child: AppBar(
              leadingWidth: narrow ? Space.touchTarget + Space.sm : null,
              titleSpacing: narrow ? Space.sm : null,
              title: Text(title, style: const TextStyle(fontSize: 16)),
              actions: [
                if (services.settings.timerVisible &&
                    widget.module.showsTimer &&
                    controller != null)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: narrow ? Space.xs : Space.sm,
                    ),
                    child: Center(
                      child: TimerLabel(
                        elapsed: controller.elapsed,
                        dimmed: controller.isPaused,
                      ),
                    ),
                  ),
                ...widget.module.buildActions(context, session),
                // On a phone the hint control follows pause into the overflow.
                // Its remaining-count badge is also the one thing on this bar that
                // could read as a consumable, and §5.3 is unambiguous about that.
                if (services.hints.enabled && !narrow)
                  _HintButton(
                    remaining: services.hints.remaining(session),
                    onPressed:
                        services.hints.canUse(session) ? _useHint : null,
                  ),
                // Pause only means something where a clock is running, so a game
                // that declined the timer gets no pause button and, if it has
                // nothing else to offer, no overflow menu either.
                //
                // On a phone with a clock, pause moves into the overflow: the bar
                // already carries a timer and the module's own actions, and keeping
                // pause visible squeezed the title down to "Easy…".
                if (canPause && !narrow)
                  IconButton(
                    tooltip: controller?.isPaused ?? false ? 'Resume' : 'Pause',
                    icon: Icon(
                      controller?.isPaused ?? false
                          ? Icons.play_arrow_outlined
                          : Icons.pause_outlined,
                    ),
                    onPressed: () {
                      if (controller == null) return;
                      controller.isPaused
                          ? controller.resume()
                          : controller.pause();
                    },
                  ),
                // Always present now: it carries Settings, which every game
                // has.
                PopupMenuButton<String>(
                    onSelected: (v) {
                      switch (v) {
                        case 'rules':
                          showHowToPlay(context, widget.module);
                        case 'settings':
                          showGameSettings(context, widget.module);
                        case 'skip':
                          _skip();
                        case 'hint':
                          _useHint();
                        case 'pause':
                          if (controller == null) return;
                          controller.isPaused
                              ? controller.resume()
                              : controller.pause();
                      }
                    },
                    itemBuilder: (_) => [
                      if (narrow && canPause)
                        PopupMenuItem(
                          value: 'pause',
                          child: Text(
                            controller?.isPaused ?? false ? 'Resume' : 'Pause',
                          ),
                        ),
                      if (narrow && services.hints.enabled)
                        PopupMenuItem(
                          value: 'hint',
                          enabled: services.hints.canUse(session),
                          child: Text(
                            'Hint (${services.hints.remaining(session)} left)',
                          ),
                        ),
                      if (isLadder)
                        const PopupMenuItem(
                          value: 'skip',
                          child: Text('Skip level'),
                        ),
                      // Reaching this from the board matters: deciding the
                      // screen is too bright, or that a helper should be on,
                      // happens mid-puzzle. Leaving the level to change it
                      // costs the player the thing they were doing.
                      const PopupMenuItem(
                        value: 'rules',
                        child: Text('How to play'),
                      ),
                      const PopupMenuItem(
                        value: 'settings',
                        child: Text('Settings'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              // The boundary is what the celebration rasterises to build the
              // trophy, and it keeps board repaints off the rest of the tree
              // while the clock ticks.
              child: RepaintBoundary(
                key: _boardKey,
                child: Container(
                  color: t.board,
                  child: widget.module.buildBoard(context, session),
                ),
              ),
            ),
            if (controller?.isPaused ?? false)
              Positioned.fill(
                child: _PauseVeil(onResume: () => controller!.resume()),
              ),
          ],
        ),
        bottomNavigationBar: session.mistakes > 0
            ? _MistakeBar(count: session.mistakes)
            : null,
      ),
    );
  }
}

class _HintButton extends StatelessWidget {
  final int remaining;
  final VoidCallback? onPressed;

  const _HintButton({required this.remaining, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.lightbulb_outline, size: 18),
      label: Text('$remaining'),
      style: TextButton.styleFrom(
        foregroundColor: onPressed == null ? t.textDisabled : t.accent,
      ),
    );
  }
}

/// Hides the board while paused, which is the only reason a pause button
/// exists in a puzzle game.
class _PauseVeil extends StatelessWidget {
  final VoidCallback onResume;

  const _PauseVeil({required this.onResume});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return GestureDetector(
      onTap: onResume,
      child: Container(
        color: t.surface,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pause_outlined, size: 32, color: t.textSecondary),
            const SizedBox(height: Space.md),
            Text('Paused', style: TextStyle(color: t.textSecondary)),
            const SizedBox(height: Space.xs),
            Text(
              'Tap to resume',
              style: TextStyle(fontSize: 12, color: t.textDisabled),
            ),
          ],
        ),
      ),
    );
  }
}

class _MistakeBar extends StatelessWidget {
  final int count;

  const _MistakeBar({required this.count});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.sm,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.close, size: 14, color: t.error),
            const SizedBox(width: Space.xs),
            Text(
              '$count mistake${count == 1 ? '' : 's'}',
              style: TextStyle(fontSize: 12, color: t.error),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the player chose on the completion sheet. Returned as the play
/// route's pop value so level select can act on it.
enum CompletionAction { next, replay, back }

/// Re-exported so modules can show the same hint budget copy if they need it.
int hintBudget() => HintService.budgetPerPuzzle;
