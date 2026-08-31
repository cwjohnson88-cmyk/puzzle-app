import 'dart:async';

import 'package:puzzle_app/shell/owner_unlock.dart';
import 'package:puzzle_app/shell/ui/splash_screen.dart';

/// Runs once before every test in this directory (Flutter's test bootstrap
/// hook). The app now launches on [SplashScreen], which holds ~4s and then
/// steps to home — in front of everything the widget tests drive. Zeroing the
/// hold here makes the splash hand off to home on the first `pumpAndSettle`, so
/// the existing `pumpApp` helpers land on the home grid unchanged.
///
/// Creator builds leave every level open; tests turn that off so lock rules
/// still get exercised.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  SplashScreen.debugHoldOverride = Duration.zero;
  OwnerUnlock.enabled = false;
  await testMain();
}
