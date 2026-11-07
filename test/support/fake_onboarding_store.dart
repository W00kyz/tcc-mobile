import 'package:route_monitor/permissions/onboarding_store.dart';

/// An [OnboardingStore] in memory that counts how often it was marked done.
class RecordingOnboardingStore implements OnboardingStore {
  RecordingOnboardingStore({this.done = false});

  bool done;
  int markDoneCalls = 0;

  @override
  Future<bool> isDone() async => done;

  @override
  Future<void> markDone() async {
    markDoneCalls++;
    done = true;
  }
}

/// A store whose device database fails on every read and write.
class ThrowingOnboardingStore implements OnboardingStore {
  @override
  Future<bool> isDone() =>
      throw StateError('Onboarding flag read failed; expected a bool.');

  @override
  Future<void> markDone() =>
      throw StateError('Onboarding flag write failed; expected a stored row.');
}
