/// Remembers, on the device, that the worker went through the permissions
/// onboarding — it is shown once, not on every start.
abstract class OnboardingStore {
  Future<bool> isDone();

  Future<void> markDone();
}
