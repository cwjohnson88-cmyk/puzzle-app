import 'package:flutter/material.dart';

import '../app.dart';
import '../progression/ladder.dart';
import '../registry/game_module.dart';
import '../session/level_launcher.dart';
import '../theme/tokens.dart';
import 'game_scaffold.dart';
import 'widgets/indicators.dart';

/// §11.2: tier tabs, grid of numbered levels with lock/complete/skip/star
/// state. Ladder games only.
class LevelSelectScreen extends StatefulWidget {
  final LadderModule module;

  const LevelSelectScreen({super.key, required this.module});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  Map<TierId, bool> _unlocked = const {};
  Map<TierId, List<LevelProgress>> _levels = const {};
  bool _loading = true;
  String? _error;

  LadderModule get module => widget.module;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: module.tiers.length, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final services = ServicesScope.of(context);
    try {
      final unlocked = await services.unlock.tierUnlocks(module);
      final levels = <TierId, List<LevelProgress>>{};
      for (final tier in module.tiers) {
        levels[tier.id] = await services.unlock.levelStates(module, tier.id);
      }
      if (!mounted) return;
      setState(() {
        _unlocked = unlocked;
        _levels = levels;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _play(TierId tier, int levelIndex) async {
    final services = ServicesScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    late final LaunchedLevel launched;
    try {
      launched = await LevelLauncher(services).launch(module, tier, levelIndex);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
      return;
    }

    if (launched.discardedForVersion) {
      messenger.showSnackBar(
        const SnackBar(content: Text('This puzzle was updated')),
      );
    }

    final action = await navigator.push<CompletionAction>(MaterialPageRoute(
      builder: (_) => PlayScreen(
        module: module,
        session: launched.session,
        par: launched.par,
      ),
    ));
    if (!mounted) return;
    await _refresh();
    if (!mounted) return;

    switch (action) {
      case CompletionAction.replay:
        await _play(tier, levelIndex);
      case CompletionAction.next:
        final levels = _levels[tier] ?? const [];
        final next = levelIndex + 1;
        // The last level of a tier has no "next"; stopping at level select is
        // the right place to land, since the following tier may have just
        // unlocked.
        if (next < levels.length && levels[next].isPlayable) {
          await _play(tier, next);
        }
      case CompletionAction.back:
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(module.displayName),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: module.tiers.length > 3,
          tabs: [
            for (final tier in module.tiers)
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_unlocked[tier.id] == false) ...[
                      Icon(Icons.lock_outline, size: 13, color: t.textDisabled),
                      const SizedBox(width: Space.xs),
                    ],
                    Text(tier.label),
                  ],
                ),
              ),
          ],
        ),
      ),
      body: _error != null
          ? _ErrorPane(message: _error!)
          : _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabs,
                  children: [
                    for (final tier in module.tiers)
                      _TierPane(
                        tier: tier,
                        unlocked: _unlocked[tier.id] ?? false,
                        levels: _levels[tier.id] ?? const [],
                        previousLabel: _previousLabel(tier.id),
                        onPlay: (i) => _play(tier.id, i),
                      ),
                  ],
                ),
    );
  }

  String _previousLabel(TierId tier) {
    final i = module.tiers.indexWhere((t) => t.id == tier);
    return i <= 0 ? '' : module.tiers[i - 1].label;
  }
}

class _TierPane extends StatelessWidget {
  final Tier tier;
  final bool unlocked;
  final List<LevelProgress> levels;
  final String previousLabel;
  final ValueChanged<int> onPlay;

  const _TierPane({
    required this.tier,
    required this.unlocked,
    required this.levels,
    required this.previousLabel,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    if (!unlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 32, color: t.textDisabled),
              const SizedBox(height: Space.md),
              Text(
                'Reach 60% of $previousLabel to unlock ${tier.label}.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.textSecondary),
              ),
              const SizedBox(height: Space.xs),
              Text(
                'Skipped levels count too, at half weight.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: t.textDisabled),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(Space.md),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 84,
        mainAxisSpacing: Space.sm,
        crossAxisSpacing: Space.sm,
        childAspectRatio: 0.95,
      ),
      itemCount: levels.length,
      itemBuilder: (context, i) => _LevelCell(
        level: levels[i],
        onTap: levels[i].isPlayable ? () => onPlay(i) : null,
      ),
    );
  }
}

class _LevelCell extends StatelessWidget {
  final LevelProgress level;
  final VoidCallback? onTap;

  const _LevelCell({required this.level, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    final (Color border, Color text, Widget? badge) = switch (level.status) {
      LevelStatus.locked => (t.gridLine, t.textDisabled, null),
      LevelStatus.unlocked => (t.gridLineStrong, t.textPrimary, null),
      LevelStatus.completed => (
          t.accent,
          t.textPrimary,
          StarRow(stars: level.stars, size: 11),
        ),
      LevelStatus.skipped => (
          t.gridLineStrong,
          t.textSecondary,
          Icon(Icons.redo, size: 12, color: t.textDisabled),
        ),
    };

    return Material(
      color: level.status == LevelStatus.completed
          ? t.accentMuted
          : t.surfaceRaised,
      borderRadius: Radii.smallAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.smallAll,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: Radii.smallAll,
            border: Border.all(color: border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (level.status == LevelStatus.locked)
                Icon(Icons.lock_outline, size: 14, color: t.textDisabled)
              else
                Text(
                  '${level.levelIndex + 1}',
                  style: Type.cellDigit.copyWith(fontSize: 16, color: text),
                ),
              if (badge != null) ...[
                const SizedBox(height: 2),
                badge,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  final String message;

  const _ErrorPane({required this.message});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: t.error, size: 28),
            const SizedBox(height: Space.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
