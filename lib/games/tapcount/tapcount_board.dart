import 'package:flutter/material.dart';

import '../../shell/registry/game_module.dart';
import '../../shell/theme/tokens.dart';
import 'tapcount_module.dart';

/// Renders only the board. Timer, pause, hint and back all belong to the shell.
class TapCountBoard extends StatefulWidget {
  final TapCountModule module;
  final GameSession session;

  const TapCountBoard({
    super.key,
    required this.module,
    required this.session,
  });

  @override
  State<TapCountBoard> createState() => _TapCountBoardState();
}

class _TapCountBoardState extends State<TapCountBoard> {
  TapState get _state => widget.session.boardState as TapState;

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

  void _count() {
    if (widget.session.isComplete) return;
    _state.taps++;
    widget.session.markChanged();
    if (_state.taps >= _state.target) widget.session.markComplete();
  }

  void _decoy() {
    if (widget.session.isComplete) return;
    widget.session.recordMistake();
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final module = widget.module;
    final showTarget =
        module.shell.settingValue<bool>(module.id, module.settings[0]);
    final shape =
        module.shell.settingValue<Object>(module.id, module.settings[1]);
    final scale =
        module.shell.settingValue<double>(module.id, module.settings[2]);

    final size = 132.0 * scale;
    final radius = shape == 'Square' ? Radii.mediumAll : BorderRadius.circular(size);

    final buttons = <Widget>[
      _BigButton(
        size: size,
        radius: radius,
        color: t.accentMuted,
        border: t.accent,
        icon: Icons.add,
        label: 'Count',
        onTap: _count,
      ),
      _BigButton(
        size: size * 0.7,
        radius: radius,
        color: t.surfaceRaised,
        border: t.gridLineStrong,
        icon: Icons.close,
        label: 'Wrong',
        onTap: _decoy,
      ),
    ];

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            showTarget ? '${_state.taps} / ${_state.target}' : '${_state.taps}',
            style: Type.cellDigit.copyWith(
              fontSize: 44,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(
            showTarget
                ? 'Tap Count until you reach the target'
                : 'Tap Count the right number of times',
            style: TextStyle(fontSize: 12, color: t.textSecondary),
          ),
          const SizedBox(height: Space.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: _state.decoyOnLeft
                ? buttons.reversed.toList()
                : buttons,
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  final double size;
  final BorderRadius radius;
  final Color color;
  final Color border;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BigButton({
    required this.size,
    required this.radius,
    required this.color,
    required this.border,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.md),
      child: Material(
        color: color,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: border)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: size * 0.28, color: t.textPrimary),
                const SizedBox(height: Space.xs),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: t.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
