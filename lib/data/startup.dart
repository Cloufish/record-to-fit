/// Runs a non-essential startup [step]; a failure must never block app launch.
Future<void> bestEffort(Future<void> Function() step) async {
  try {
    await step();
  } catch (_) {}
}
