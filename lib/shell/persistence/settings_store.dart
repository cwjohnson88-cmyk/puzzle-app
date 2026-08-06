import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;

import '../registry/game_module.dart';
import '../theme/tokens.dart';
import 'db.dart';

/// Global settings (§7) plus the module-declared per-game values, all in the
/// one `settings` table. Values are cached in memory after [load] so a widget
/// rebuild never awaits the database.
class SettingsStore extends ChangeNotifier {
  static const kThemeMode = 'theme_mode';
  static const kAccent = 'accent';
  static const kHaptics = 'haptics';
  static const kSound = 'sound';
  static const kHintsEnabled = 'hints_enabled';
  static const kTimerVisible = 'timer_visible';

  final AppDatabase _db;
  final Map<String, Object?> _values = {};

  SettingsStore(this._db);

  Future<void> load() async {
    final raw = await _db.allSettings();
    _values
      ..clear()
      ..addAll(raw.map((k, v) => MapEntry(k, jsonDecode(v))));
    notifyListeners();
  }

  // ------------------------------------------------------------ generic

  T get<T>(String key, T fallback) {
    final v = _values[key];
    return v is T ? v : fallback;
  }

  Future<void> set(String key, Object? value) async {
    if (_values[key] == value) return;
    _values[key] = value;
    await _db.putSetting(key, jsonEncode(value));
    notifyListeners();
  }

  // ------------------------------------------------------------- global

  ThemeMode get themeMode => switch (get<String>(kThemeMode, 'system')) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> setThemeMode(ThemeMode mode) => set(kThemeMode, mode.name);

  AccentOption get accent => Accents.byId(get<String>(kAccent, Accents.fallback));

  Future<void> setAccent(String id) => set(kAccent, id);

  bool get haptics => get<bool>(kHaptics, true);

  bool get sound => get<bool>(kSound, true);

  /// §9: hints default OFF. When off, no hint button appears anywhere.
  bool get hintsEnabled => get<bool>(kHintsEnabled, false);

  bool get timerVisible => get<bool>(kTimerVisible, true);

  // ----------------------------------------------------------- per game

  T gameSetting<T>(String gameId, GameSetting setting) {
    final v = _values[setting.storageKey(gameId)];
    if (v is T) return v;
    // Sliders come back from JSON as int when the stored value was whole.
    if (T == double && v is num) return v.toDouble() as T;
    return setting.defaultValue as T;
  }

  Future<void> setGameSetting(
    String gameId,
    GameSetting setting,
    Object? value,
  ) =>
      set(setting.storageKey(gameId), value);

  /// Clears a game's own settings. Used by "reset progress" so a reset really
  /// does return the game to first-run state.
  Future<void> clearGameSettings(String gameId, List<GameSetting> settings) async {
    for (final s in settings) {
      final key = s.storageKey(gameId);
      if (!_values.containsKey(key)) continue;
      _values.remove(key);
      await _db.putSetting(key, jsonEncode(s.defaultValue));
    }
    notifyListeners();
  }
}
