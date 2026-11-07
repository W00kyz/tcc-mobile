/// Remembers, on the device, that the worker went through the permissions
/// onboarding — it is shown once, not on every start.
abstract class OnboardingStore {
  /// Whether the onboarding was already finished on this device.
  ///
  ///     if (await store.isDone()) return;
  Future<bool> isDone();

  /// Records that the onboarding was finished; idempotent.
  ///
  ///     await store.markDone();
  Future<void> markDone();
}
