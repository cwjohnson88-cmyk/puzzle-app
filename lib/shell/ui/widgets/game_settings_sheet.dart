import 'package:flutter/material.dart';

import '../../app.dart';
import '../../registry/game_module.dart';
import '../../theme/tokens.dart';

/// One row for one [GameSetting]. Shared by the settings screen and by the
/// in-game sheet, so a game's options read and behave identically wherever the
/// player reaches them.
class GameSettingTile extends StatelessWidget {
  final GameModule module;
  final GameSetting setting;
  final VoidCallback onChanged;

  const GameSettingTile({
    super.key,
    required this.module,
    required this.setting,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final s = ServicesScope.of(context).settings;

    switch (setting.type) {
      case SettingType.toggle:
        return SwitchListTile(
          title: Text(setting.label),
          value: s.gameSetting<bool>(module.id, setting),
          onChanged: (v) async {
            await s.setGameSetting(module.id, setting, v);
            onChanged();
          },
        );
      case SettingType.choice:
        return ListTile(
          title: Text(setting.label),
          trailing: DropdownButton<Object>(
            value: s.gameSetting<Object>(module.id, setting),
            underline: const SizedBox.shrink(),
            onChanged: (v) async {
              if (v == null) return;
              await s.setGameSetting(module.id, setting, v);
              onChanged();
            },
            items: [
              for (final c in setting.choices ?? const [])
                DropdownMenuItem(value: c, child: Text('$c')),
            ],
          ),
        );
      case SettingType.slider:
        final value = s.gameSetting<double>(module.id, setting);
        return ListTile(
          title: Text('${setting.label}: ${value.toStringAsFixed(2)}'),
          subtitle: Slider(
            value: value.clamp(setting.min, setting.max),
            min: setting.min,
            max: setting.max,
            divisions: setting.divisions,
            onChanged: (v) async {
              await s.setGameSetting(module.id, setting, v);
              onChanged();
            },
          ),
        );
    }
  }
}

/// The theme switch, wherever it is needed.
///
/// It lives in Settings too, but a player deciding the screen is too bright is
/// mid-puzzle, not browsing a settings screen — and leaving the board to change
/// it, on a game with a running clock, costs them the thing they are doing.
class ThemeModeTile extends StatelessWidget {
  final VoidCallback onChanged;

  const ThemeModeTile({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final s = ServicesScope.of(context).settings;
    return ListTile(
      leading: const Icon(Icons.brightness_6_outlined),
      title: const Text('Theme'),
      trailing: SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
          ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode)),
          ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode)),
        ],
        selected: {s.themeMode},
        onSelectionChanged: (v) async {
          await s.setThemeMode(v.first);
          onChanged();
        },
      ),
    );
  }
}

/// Opens this game's own options over the board, without leaving it.
Future<void> showGameSettings(BuildContext context, GameModule module) {
  final services = ServicesScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => ServicesScope(
      services: services,
      child: _GameSettingsSheet(module: module),
    ),
  );
}

class _GameSettingsSheet extends StatefulWidget {
  final GameModule module;

  const _GameSettingsSheet({required this.module});

  @override
  State<_GameSettingsSheet> createState() => _GameSettingsSheetState();
}

class _GameSettingsSheetState extends State<_GameSettingsSheet> {
  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.sm),
              child: Text(
                widget.module.displayName,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                ),
              ),
            ),
            const ThemeModeTile(onChanged: _noop),
            const Divider(height: 1),
            for (final setting in widget.module.settings)
              GameSettingTile(
                module: widget.module,
                setting: setting,
                onChanged: _refresh,
              ),
            if (widget.module.settings.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Space.md),
                child: Text(
                  'This game has no options of its own.',
                  style: TextStyle(color: t.textSecondary),
                ),
              ),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
  }
}

/// The theme tile drives the whole app through the settings store, which the
/// root already listens to, so the sheet has nothing of its own to rebuild.
void _noop() {}
