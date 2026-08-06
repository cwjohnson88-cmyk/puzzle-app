import 'package:flutter/material.dart';

import '../app.dart';
import '../registry/game_module.dart';
import '../registry/registry.dart';
import '../theme/tokens.dart';
import 'level_select_screen.dart';
import 'settings_screen.dart';
import 'widgets/indicators.dart';

/// §11.1: a grid of game tiles. No hero art, no news feed, no daily-challenge
/// banner.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Bumped after returning from a game so every tile refetches its progress.
  int _revision = 0;

  Future<void> _open(GameModule module) async {
    final Widget destination = switch (module) {
      LadderModule m => LevelSelectScreen(module: m),
      FreePlayModule m => _FreePlayHost(module: m),
      _ => const SizedBox.shrink(),
    };
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => destination),
    );
    if (mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Puzzles'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              if (mounted) setState(() => _revision++);
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = switch (constraints.maxWidth) {
            > 1100 => 4,
            > 760 => 3,
            > 420 => 2,
            _ => 1,
          };
          // A single column needs a much wider tile, or each one is over 200dp
          // tall and a phone shows three games. Measured on a 360dp-wide
          // handset, where the desktop ratio gave a screen and a half per game.
          final aspect = switch (columns) {
            1 => 2.9,
            2 => 1.35,
            _ => 1.55,
          };
          return GridView.builder(
            padding: const EdgeInsets.all(Space.md),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: Space.md,
              crossAxisSpacing: Space.md,
              childAspectRatio: aspect,
            ),
            itemCount: installedModules.length,
            itemBuilder: (context, i) {
              final module = installedModules[i];
              return _GameTile(
                key: ValueKey('${module.id}-$_revision'),
                module: module,
                tokens: t,
                onTap: () => _open(module),
              );
            },
          );
        },
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  final GameModule module;
  final PuzzleTokens tokens;
  final VoidCallback onTap;

  const _GameTile({
    super.key,
    required this.module,
    required this.tokens,
    required this.onTap,
  });

  Future<({String subtitle, double? fraction})> _summary(
    BuildContext context,
  ) async {
    final services = ServicesScope.of(context);
    if (module is LadderModule) {
      final m = module as LadderModule;
      final fraction = await services.unlock.overallCompletion(m);
      final total =
          m.tiers.fold<int>(0, (sum, tier) => sum + tier.levelCount);
      final done = (fraction * total).round();
      return (subtitle: '$done of $total complete', fraction: fraction);
    }
    if (module is FreePlayModule) {
      final p = await (module as FreePlayModule).summarize();
      return (subtitle: p.subtitle, fraction: p.fraction);
    }
    return (subtitle: '', fraction: null);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.surfaceRaised,
      borderRadius: Radii.mediumAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.mediumAll,
        child: Container(
          padding: const EdgeInsets.all(Space.md),
          decoration: BoxDecoration(
            borderRadius: Radii.mediumAll,
            border: Border.all(color: tokens.gridLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(module.icon, size: 24, color: tokens.textPrimary),
              const Spacer(),
              Text(
                module.displayName,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: Space.xs),
              FutureBuilder<({String subtitle, double? fraction})>(
                future: _summary(context),
                builder: (context, snap) {
                  final data = snap.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data?.subtitle ?? ' ',
                        style: TextStyle(
                          fontSize: 12,
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      ThinProgressBar(fraction: data?.fraction ?? 0),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wraps a free-play module's own entry screen in shell chrome so the module
/// does not have to build an AppBar or know about navigation.
class _FreePlayHost extends StatelessWidget {
  final FreePlayModule module;

  const _FreePlayHost({required this.module});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(module.displayName)),
        body: module.buildEntry(context),
      );
}
