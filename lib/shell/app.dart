import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'hints/hint_service.dart';
import 'persistence/db.dart';
import 'persistence/settings_store.dart';
import 'progression/seed_manifest.dart';
import 'progression/unlock_service.dart';
import 'registry/game_module.dart';
import 'registry/registry.dart';
import 'scoring/score_service.dart';
import 'session/session_repository.dart';
import 'theme/dark.dart';
import 'theme/light.dart';
import 'ui/splash_screen.dart';

/// Everything the shell hands to a screen. Passed down by [ServicesScope]
/// rather than a DI package — there is one instance for the app's lifetime.
class AppServices implements ShellAccess {
  final AppDatabase db;
  final SettingsStore settings;
  final UnlockService unlock;
  final ScoreService scores;
  final HintService hints;
  final SessionRepository sessions;
  final SeedManifestLoader manifests;

  AppServices({
    required this.db,
    required this.settings,
    required this.unlock,
    required this.scores,
    required this.hints,
    required this.sessions,
    required this.manifests,
  });

  factory AppServices.bootstrap(AppDatabase db, SettingsStore settings) {
    final services = AppServices(
      db: db,
      settings: settings,
      unlock: UnlockService(db),
      scores: ScoreService(db),
      hints: HintService(settings),
      sessions: SessionRepository(db),
      manifests: SeedManifestLoader(readAsset: rootBundle.loadString),
    );
    for (final module in installedModules) {
      module.bindShell(services);
    }
    return services;
  }

  // -------------------------------------------------------- ShellAccess

  @override
  Future<List<SavedSession>> savedSessions(String gameId) async {
    final rows = await sessions.listFor(gameId);
    return [
      for (final r in rows)
        SavedSession(
          id: r.id,
          gameId: r.gameId,
          label: r.label,
          thumbnailPath: r.thumbnailPath,
          elapsed: Duration(milliseconds: r.elapsedMs),
          updatedAt: r.updatedAt,
        ),
    ];
  }

  @override
  Future<void> persist(GameModule module, GameSession session) =>
      sessions.save(module, session);

  @override
  Future<GameSession?> restoreSession(GameModule module, String sessionId) =>
      sessions.restoreById(module, sessionId).then((r) => r.session);

  @override
  Future<void> discardSession(String sessionId) => sessions.delete(sessionId);

  @override
  T settingValue<T>(String gameId, GameSetting setting) =>
      settings.gameSetting<T>(gameId, setting);

  @override
  Future<void> setSettingValue(
    String gameId,
    GameSetting setting,
    Object? value,
  ) =>
      settings.setGameSetting(gameId, setting, value);
}

class ServicesScope extends InheritedWidget {
  final AppServices services;

  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  static AppServices of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ServicesScope>()!
      .services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      services != oldWidget.services;
}

class PuzzleApp extends StatefulWidget {
  final AppServices services;

  const PuzzleApp({super.key, required this.services});

  @override
  State<PuzzleApp> createState() => _PuzzleAppState();
}

class _PuzzleAppState extends State<PuzzleApp> with WidgetsBindingObserver {
  SettingsStore get _settings => widget.services.settings;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final accent = _settings.accent;

    return ServicesScope(
      services: widget.services,
      child: MaterialApp(
        title: 'Puzzles',
        debugShowCheckedModeBanner: false,
        themeMode: _settings.themeMode,
        theme: lightTheme(accent.light),
        darkTheme: darkTheme(accent.dark),
        // Flutter's Windows accessibility bridge access-violates while updating
        // the semantics tree, killing the process natively a few seconds after
        // launch. Suppressing semantics on Windows only keeps accessibility
        // intact everywhere else. This must wrap the whole app rather than the
        // home screen, because dialogs and sheets render in the overlay above
        // it and would otherwise still crash.
        builder: (context, child) {
          final app = child ?? const SizedBox.shrink();
          final isWindows = !kIsWeb && Platform.isWindows;
          return isWindows ? ExcludeSemantics(child: app) : app;
        },
        home: const SplashScreen(),
      ),
    );
  }
}
