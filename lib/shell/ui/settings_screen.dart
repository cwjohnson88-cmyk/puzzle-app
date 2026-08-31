import 'package:flutter/material.dart';

import '../app.dart';
import '../persistence/settings_store.dart';
import '../registry/game_module.dart';
import '../registry/registry.dart';
import '../theme/tokens.dart';
import 'stats_screen.dart';

/// §11.7: global section plus one expandable section per game.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final services = ServicesScope.of(context);
    final s = services.settings;
    final t = PuzzleTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _SectionHeader('Appearance'),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.xs,
              Space.md,
              Space.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Theme', style: TextStyle(color: t.textPrimary)),
                ),
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Dark'),
                    ),
                  ],
                  selected: {_effectiveTheme(context, s)},
                  onSelectionChanged: (sel) async {
                    await s.setThemeMode(sel.first);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.sm,
              Space.md,
              Space.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Accent',
                    style: TextStyle(color: t.textPrimary),
                  ),
                ),
                for (final a in Accents.options)
                  Padding(
                    padding: const EdgeInsets.only(left: Space.sm),
                    child: _AccentSwatch(
                      option: a,
                      selected: s.accent.id == a.id,
                      onTap: () async {
                        await s.setAccent(a.id);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),

          _SectionHeader('Play'),
          _Toggle(
            label: 'Timer visible',
            value: s.timerVisible,
            onChanged: (v) => _set(s, SettingsStore.kTimerVisible, v),
          ),
          _Toggle(
            label: 'Hints enabled',
            subtitle: 'Three per puzzle. Using one gives up a third star.',
            value: s.hintsEnabled,
            onChanged: (v) => _set(s, SettingsStore.kHintsEnabled, v),
          ),
          _Toggle(
            label: 'Haptics',
            value: s.haptics,
            onChanged: (v) => _set(s, SettingsStore.kHaptics, v),
          ),
          _Toggle(
            label: 'Sound',
            value: s.sound,
            onChanged: (v) => _set(s, SettingsStore.kSound, v),
          ),
          const Divider(),

          _SectionHeader('Games'),
          for (final module in installedModules)
            _GameSection(module: module, onChanged: () => setState(() {})),
          const Divider(),

          ListTile(
            leading: const Icon(Icons.bar_chart_outlined),
            title: const Text('Stats'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const StatsScreen()),
            ),
          ),
          const SizedBox(height: Space.lg),
          Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Text(
              'This app makes no network connections. Everything is stored on '
              'this device only.',
              style: TextStyle(fontSize: 12, color: t.textDisabled),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _set(SettingsStore s, String key, Object? value) async {
    await s.set(key, value);
    if (mounted) setState(() {});
  }

  /// The toggle offers only Light and Dark. An older stored 'system' value (or a
  /// first run) resolves to whichever the OS is showing right now, so the control
  /// always has exactly one segment selected and matches what is on screen.
  ThemeMode _effectiveTheme(BuildContext context, SettingsStore s) {
    final mode = s.themeMode;
    if (mode == ThemeMode.system) {
      return MediaQuery.platformBrightnessOf(context) == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light;
    }
    return mode;
  }
}

class _AccentSwatch extends StatelessWidget {
  final AccentOption option;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSwatch({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    final color = option.forBrightness(Theme.of(context).brightness);
    return Tooltip(
      message: option.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.smallAll,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: color,
            borderRadius: Radii.smallAll,
            border: Border.all(
              color: selected ? t.textPrimary : t.gridLine,
              width: selected ? 2 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader(this.label);

  @override
  Widget build(BuildContext context) {
    final t = PuzzleTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.md, Space.lg, Space.md, Space.sm),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w600,
          color: t.textSecondary,
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Toggle({
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile(
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: onChanged,
      );
}

/// One expandable section per game, built from the module's declared settings
/// plus the shell's own reset action.
class _GameSection extends StatelessWidget {
  final GameModule module;
  final VoidCallback onChanged;

  const _GameSection({required this.module, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final services = ServicesScope.of(context);
    final s = services.settings;

    return ExpansionTile(
      leading: Icon(module.icon),
      title: Text(module.displayName),
      childrenPadding: const EdgeInsets.only(bottom: Space.sm),
      children: [
        for (final setting in module.settings)
          _buildSetting(context, s, setting),
        ListTile(
          leading: Icon(
            Icons.restart_alt,
            color: PuzzleTokens.of(context).error,
          ),
          title: Text(
            'Reset ${module.displayName} progress',
            style: TextStyle(color: PuzzleTokens.of(context).error),
          ),
          onTap: () => _confirmReset(context),
        ),
      ],
    );
  }

  Widget _buildSetting(
    BuildContext context,
    SettingsStore s,
    GameSetting setting,
  ) {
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
        final current = s.gameSetting<Object>(module.id, setting);
        return ListTile(
          title: Text(setting.label),
          trailing: DropdownButton<Object>(
            value: current,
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

  Future<void> _confirmReset(BuildContext context) async {
    final services = ServicesScope.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset ${module.displayName}?'),
        content: const Text(
          'Deletes every level result, best time and saved puzzle for this '
          'game. Other games are unaffected. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    // Free-play games keep files on disk (Jigsaw's imported photos), which the
    // database rows point at but do not contain. Release them before the rows
    // are gone, or the reset leaves the photos orphaned with nothing to find
    // them by. A no-op for every ladder game.
    for (final saved in await services.sessions.listFor(module.id)) {
      final restored = await services.sessions.restoreById(module, saved.id);
      final session = restored.session;
      if (session != null) await module.disposeSessionResources(session);
    }

    await services.db.resetGame(module.id);
    await services.settings.clearGameSettings(module.id, <GameSetting>[
      ...module.settings,
      ...module.progressSettings,
    ]);
    onChanged();
    messenger.showSnackBar(
      SnackBar(content: Text('${module.displayName} progress reset')),
    );
  }
}
