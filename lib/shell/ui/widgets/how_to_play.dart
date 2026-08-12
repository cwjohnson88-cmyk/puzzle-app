import 'package:flutter/material.dart';

import '../../registry/game_module.dart';
import '../../theme/tokens.dart';

/// The rules of one game, for somebody who has never played it.
///
/// A sheet rather than a screen: it is something you glance at with the board
/// still behind you, and dismiss. It is reachable from the level select — where
/// a newcomer is deciding whether to try the game at all — and from the board
/// itself, which is where the question usually occurs to you.
Future<void> showHowToPlay(BuildContext context, GameModule module) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, scroll) =>
          _HowToPlay(module: module, controller: scroll),
    ),
  );
}

class _HowToPlay extends StatelessWidget {
  final GameModule module;
  final ScrollController controller;

  const _HowToPlay({required this.module, required this.controller});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.xl),
      children: [
        Row(
          children: [
            Icon(module.icon, color: t.accent),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Text(
                'How to play ${module.displayName}',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                ),
              ),
            ),
          ],
        ),
        if (module.objective.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          Container(
            padding: const EdgeInsets.all(Space.md),
            decoration: BoxDecoration(
              color: t.accentMuted,
              borderRadius: Radii.smallAll,
            ),
            child: Text(
              module.objective,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: t.textPrimary,
              ),
            ),
          ),
        ],
        const SizedBox(height: Space.lg),
        for (var i = 0; i < module.howToPlay.length; i++)
          _Step(index: i + 1, text: module.howToPlay[i], tokens: t),
        if (module.tips.isNotEmpty) ...[
          const SizedBox(height: Space.lg),
          Text(
            'Tips',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: Space.sm),
          for (final tip in module.tips)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: Space.sm),
                    child: Icon(Icons.circle, size: 6, color: t.textSecondary),
                  ),
                  Expanded(
                    child: Text(
                      tip,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// A numbered rule. The number is the point: these are read in order by
/// somebody working out what the game even is.
class _Step extends StatelessWidget {
  final int index;
  final String text;
  final PuzzleTokens tokens;

  const _Step({
    required this.index,
    required this.text,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.accent,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
