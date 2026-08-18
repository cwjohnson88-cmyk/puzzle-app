import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'shell/app.dart';
import 'shell/persistence/db.dart';
import 'shell/persistence/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Portrait only. Every board is sized off the shorter screen edge and the
  // keypad is stacked beneath it in a plain Column — in landscape the content
  // is taller than the space it is given and the keypad is pushed off-screen.
  // The app is portrait-tuned throughout (§11 layouts, the capture rig, the
  // phone-layout rules); locking it here removes a whole class of overflow
  // rather than re-solving every board for a width nobody plays a puzzle at.
  await SystemChrome.setPreferredOrientations(
    const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );

  // Everything here is device-local. There is no network call anywhere in this
  // app by design (§1): no analytics, no crash reporting, no remote config.
  final db = AppDatabase();
  final settings = SettingsStore(db);
  await settings.load();

  runApp(PuzzleApp(services: AppServices.bootstrap(db, settings)));
}
