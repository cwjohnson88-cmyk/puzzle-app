/// Creator / developer switch.
///
/// True = every ladder tier, every level, and every computer-opponent rung
/// are playable. Personal phone builds leave this on. A public store build
/// must pass `--dart-define=OWNER_UNLOCK=false` so the normal play-to-unlock
/// rules apply.
///
/// Mutable so widget tests can turn it off and still exercise lock rules.
class OwnerUnlock {
  OwnerUnlock._();

  static bool enabled =
      const bool.fromEnvironment('OWNER_UNLOCK', defaultValue: true);
}
