import 'package:flutter/material.dart';

import '../app.dart';
import '../registry/game_module.dart';
import '../registry/registry.dart';
import '../scoring/run_record.dart';
import '../theme/tokens.dart';
import 'widgets/indicators.dart';

/// §11.8 / §5: a small table, not a dashboard. Best times are per generator
/// version, so a generator change starts a fresh leaderboard rather than
/// silently comparing times on two different puzzles.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = ServicesScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Stats')),
      body: ListView(
        padding: const EdgeInsets.all(Space.md),
        children: [
          for (final module in ladderModules)
            FutureBuilder<List<GameStats>>(
              future: services.scores.statsFor(module),
              builder: (context, snap) => _GameStatsTable(
                module: module,
                rows: snap.data ?? const [],
              ),
            ),
        ],
      ),
    );
  }
}

class _GameStatsTable extends StatelessWidget {
  final LadderModule module;
  final List<GameStats> rows;

  const _GameStatsTable({required this.module, required this.rows});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(module.icon, size: 18, color: t.textPrimary),
              const SizedBox(width: Space.sm),
              Text(
                module.displayName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(1.4),
              2: FlexColumnWidth(1.2),
              3: FlexColumnWidth(1),
            },
            border: TableBorder(
              horizontalInside: BorderSide(color: t.gridLine),
            ),
            children: [
              TableRow(
                children: [
                  _Head('Tier'),
                  _Head('Done'),
                  _Head('Best'),
                  _Head('Stars'),
                ],
              ),
              for (final r in rows)
                TableRow(
                  children: [
                    _Cell(module.tierById(r.tier).label),
                    _Cell('${r.completed}/${r.levelCount}'
                        '${r.skipped > 0 ? '  (${r.skipped} skipped)' : ''}'),
                    _Cell(r.bestTime == null
                        ? '—'
                        : TimerLabel.format(r.bestTime!)),
                    _Cell('${r.totalStars}'),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Head extends StatelessWidget {
  final String text;

  const _Head(this.text);

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w600,
          color: t.textSecondary,
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final String text;

  const _Cell(this.text);

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Text(
        text,
        style: Type.cellDigit.copyWith(fontSize: 13, color: t.textPrimary),
      ),
    );
  }
}
