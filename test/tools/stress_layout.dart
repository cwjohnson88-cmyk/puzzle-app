import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_app/games/cryptogram/cryptogram_module.dart';
import 'package:puzzle_app/games/wordsearch/wordsearch_module.dart';
import 'package:puzzle_app/shell/app.dart';
import 'package:puzzle_app/shell/hints/hint_service.dart';
import 'package:puzzle_app/shell/persistence/db.dart';
import 'package:puzzle_app/shell/persistence/settings_store.dart';
import 'package:puzzle_app/shell/progression/seed_manifest.dart';
import 'package:puzzle_app/shell/progression/unlock_service.dart';
import 'package:puzzle_app/shell/registry/game_module.dart';
import 'package:puzzle_app/shell/registry/registry.dart';
import 'package:puzzle_app/shell/scoring/score_service.dart';
import 'package:puzzle_app/shell/session/level_launcher.dart';
import 'package:puzzle_app/shell/session/session_repository.dart';
import 'package:puzzle_app/shell/theme/dark.dart';
import 'package:puzzle_app/shell/theme/light.dart';
import 'package:puzzle_app/shell/ui/game_scaffold.dart';

/// Squeezes every board into conditions nobody has tried: a small handset, and
/// a player who has turned system text size up. Overflow is reported by Flutter
/// as an exception during layout, so this just counts them per case.
void main() {
  late AppDatabase db;
  late AppServices services;

  final manifests = {
    for (final f in Directory('assets/manifests').listSync().whereType<File>())
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
  };
  final wordlists = {
    for (final n in ['words.txt', 'blocklist.txt'])
      'assets/wordlist/$n': File('assets/wordlist/$n').readAsStringSync(),
  };
  final corpus = File('assets/cryptogram_texts/texts.json').readAsStringSync();

  setUp(() async {
    WordSearchModule.debugAssetReader = (p) async => wordlists[p]!;
    CryptogramModule.debugAssetReader = (_) async => corpus;
    db = AppDatabase.withExecutor(NativeDatabase.memory());
    final settings = SettingsStore(db);
    await settings.load();
    services = AppServices(
      db: db,
      settings: settings,
      unlock: UnlockService(db),
      scores: ScoreService(db),
      hints: HintService(settings),
      sessions: SessionRepository(db),
      manifests: SeedManifestLoader(
        readAsset: (p) async => manifests[p] ?? (throw StateError('no $p')),
      ),
    );
    for (final m in installedModules) {
      m.bindShell(services);
    }
  });

  tearDown(() {
    WordSearchModule.debugAssetReader = null;
    CryptogramModule.debugAssetReader = null;
    return db.close();
  });

  const cases = [
    (name: 'small phone 320x640', w: 320.0, h: 640.0, scale: 1.0),
    (name: 'text scale 1.3', w: 375.0, h: 812.0, scale: 1.3),
    (name: 'text scale 2.0', w: 375.0, h: 812.0, scale: 2.0),
    (name: 'small + text 1.5', w: 320.0, h: 640.0, scale: 1.5),
    // CONTROL. Absurd on purpose: if this reports zero overflows the detector
    // is broken and every clean result above is worthless.
    (name: 'CONTROL absurd 200x320 @2.5', w: 200.0, h: 320.0, scale: 2.5),
  ];

  for (final c in cases) {
    for (final module in installedModules.whereType<LadderModule>()) {
      for (final tierIndex in [0, -1]) {
        final tierLabel = tierIndex == 0 ? 'easiest' : 'hardest';
        testWidgets('${module.id} $tierLabel — ${c.name}', (tester) async {
          tester.view.physicalSize = Size(c.w * 3, c.h * 3);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.reset);

          final tier = tierIndex == 0
              ? module.tiers.first.id
              : module.tiers.last.id;
          final launched =
              await LevelLauncher(services).launch(module, tier, 0);

          final errors = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (details) {
            errors.add(details.exceptionAsString().split('\n').first);
          };

          await tester.pumpWidget(ServicesScope(
            services: services,
            child: MaterialApp(
              theme: lightTheme(darkTokens(const Color(0xFF2F55C4)).accent),
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(c.scale)),
                child: PlayScreen(
                  module: module,
                  session: launched.session,
                  par: launched.par,
                ),
              ),
            ),
          ));
          await tester.pumpAndSettle();
          FlutterError.onError = previous;

          if (errors.isNotEmpty) {
            // ignore: avoid_print
            print('LAYOUT ${module.id}/$tierLabel @ ${c.name}: '
                '${errors.length} — ${errors.toSet().join(' | ')}');
          }
        });
      }
    }
  }
}
