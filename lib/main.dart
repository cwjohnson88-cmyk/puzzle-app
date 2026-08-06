import 'package:flutter/material.dart';

import 'shell/app.dart';
import 'shell/persistence/db.dart';
import 'shell/persistence/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Everything here is device-local. There is no network call anywhere in this
  // app by design (§1): no analytics, no crash reporting, no remote config.
  final db = AppDatabase();
  final settings = SettingsStore(db);
  await settings.load();

  runApp(PuzzleApp(services: AppServices.bootstrap(db, settings)));
}
