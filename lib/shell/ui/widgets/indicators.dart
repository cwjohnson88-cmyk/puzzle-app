import 'package:flutter/material.dart';

import '../../theme/tokens.dart';

/// The one progress affordance in the app. Accent is allowed here (§10:
/// selection, focus and progress only).
class ThinProgressBar extends StatelessWidget {
  final double fraction;
  final double height;

  const ThinProgressBar({super.key, required this.fraction, this.height = 3});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: LinearProgressIndicator(
          value: fraction.clamp(0.0, 1.0),
          backgroundColor: t.gridLine,
          valueColor: AlwaysStoppedAnimation(t.accent),
        ),
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  final int stars;
  final double size;

  const StarRow({super.key, required this.stars, this.size = 14});

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final earned = i < stars;
        return Icon(
          earned ? Icons.star : Icons.star_border,
          size: size,
          color: earned ? t.accent : t.textDisabled,
        );
      }),
    );
  }
}

/// Tabular figures, so the digits do not jitter as the clock runs (§10).
class TimerLabel extends StatelessWidget {
  final Duration elapsed;
  final bool dimmed;

  const TimerLabel({super.key, required this.elapsed, this.dimmed = false});

  static String format(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Text(
      format(elapsed),
      style: Type.timer.copyWith(
        color: dimmed ? t.textSecondary : t.textPrimary,
      ),
    );
  }
}
