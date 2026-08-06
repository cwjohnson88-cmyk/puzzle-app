import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../app.dart';
import '../hints/hint_service.dart';
import '../registry/game_module.dart';
import '../scoring/run_record.dart';
import '../session/game_controller.dart';
import '../theme/tokens.dart';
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

    // §6: the app will be killed mid-puzzle constantly. Flush on every exit
    // path the platform gives us.
    _lifecycle = AppLifecycleListener(
      onInactive: () => _controller?.flush(),
      onHide: () => _controller?.flush(),
      onPause: () => _controller?.flush(),
      onDetach: () => _controller?.flush(),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _controller?.removeListener(_onTick);
    _controller?.dispose();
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
    }
    if (!mounted) return;
    if (services.settings.haptics) HapticFeedback.mediumImpact();
    await _showCompletionSheet();
  }

  Future<void> _showCompletionSheet() async {
    final action = await showModalBottomSheet<CompletionAction>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _CompletionSheet(
        session: widget.session,
        run: _run,
        stars: _stars,
        par: widget.par,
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

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) => _controller?.flush(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(title, style: const TextStyle(fontSize: 16)),
          actions: [
            if (services.settings.timerVisible &&
                widget.module.showsTimer &&
                controller != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                child: Center(
                  child: TimerLabel(
                    elapsed: controller.elapsed,
                    dimmed: controller.isPaused,
                  ),
                ),
              ),
            ...widget.module.buildActions(context, session),
            if (services.hints.enabled)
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
            if ((narrow && canPause) || isLadder)
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'skip':
                      _skip();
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
                  if (isLadder)
                    const PopupMenuItem(
                      value: 'skip',
                      child: Text('Skip level'),
                    ),
                ],
              ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: t.board,
                child: widget.module.buildBoard(context, session),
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

/// §11.6: time, mistakes, stars, next / replay / back.
class _CompletionSheet extends StatelessWidget {
  final GameSession session;
  final RunRecord? run;

  /// As computed by the module and stored, not recomputed here.
  final int stars;
  final Duration? par;

  const _CompletionSheet({
    required this.session,
    required this.run,
    required this.stars,
    required this.par,
  });

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_outline, color: t.success),
                const SizedBox(width: Space.sm),
                Text(
                  'Solved',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                const Spacer(),
                if (run != null) StarRow(stars: stars, size: 20),
              ],
            ),
            const SizedBox(height: Space.lg),
            _StatLine(
              label: 'Time',
              value: TimerLabel.format(session.elapsed),
            ),
            if (par != null)
              _StatLine(label: 'Par', value: TimerLabel.format(par!)),
            _StatLine(label: 'Mistakes', value: '${session.mistakes}'),
            _StatLine(label: 'Hints', value: '${session.hintsUsed}'),
            const SizedBox(height: Space.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(CompletionAction.back),
                    child: const Text('Back'),
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(CompletionAction.replay),
                    child: const Text('Replay'),
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pop(CompletionAction.next),
                    child: const Text('Next'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

}

class _StatLine extends StatelessWidget {
  final String label;
  final String value;

  const _StatLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: t.textSecondary)),
          Text(
            value,
            style: Type.timer.copyWith(color: t.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// Re-exported so modules can show the same hint budget copy if they need it.
int hintBudget() => HintService.budgetPerPuzzle;
