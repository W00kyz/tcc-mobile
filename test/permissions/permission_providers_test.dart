import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/onboarding_store.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permission_states.dart';
import 'package:route_monitor/ui/app_foreground.dart';

import '../routing/map_home_fakes.dart';
import '../support/fake_onboarding_store.dart';

/// [AppInForeground] driven by the test instead of the lifecycle binding.
class _ControlledForeground extends AppInForeground {
  @override
  bool build() => true;

  // A test double: the call reads as the lifecycle event it simulates.
  // ignore: use_setters_to_change_properties, avoid_positional_boolean_parameters
  void set(bool value) => state = value;
}

/// [FakePermissions] whose plugin can be made to fail, as permission_handler
/// does on the platform side.
class _FlakyPermissions extends FakePermissions {
  _FlakyPermissions({super.cameraGranted});

  bool readsThrow = false;

  /// The camera request is granted by the OS and then the plugin fails.
  bool requestThrows = false;

  @override
  Future<bool> isCameraGranted() {
    if (readsThrow) throw PlatformException(code: 'read-failed');
    return super.isCameraGranted();
  }

  @override
  Future<bool> requestCamera() async {
    if (!requestThrows) return super.requestCamera();
    cameraGranted = true;
    throw PlatformException(code: 'request-failed');
  }
}

ProviderContainer _container(FakePermissions port, _ControlledForeground fg) {
  final container = ProviderContainer(
    overrides: [
      permissionPortProvider.overrideWithValue(port),
      appInForegroundProvider.overrideWith(() => fg),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

ProviderContainer _onboardingContainer(
  FakePermissions port,
  OnboardingStore store,
) {
  final container = ProviderContainer(
    overrides: [
      permissionPortProvider.overrideWithValue(port),
      onboardingStoreProvider.overrideWithValue(store),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Reads [onboardingPendingProvider] once its asynchronous load has settled.
Future<bool> _settledPending(ProviderContainer container) async {
  container.listen(onboardingPendingProvider, (_, _) {});
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  return container.read(onboardingPendingProvider);
}

void main() {
  test('states_are_read_again_after_a_request', () async {
    final port = FakePermissions(cameraGranted: false);
    final container = _container(port, _ControlledForeground());
    final before = await container.read(permissionStatesProvider.future);
    expect(before[AppPermission.camera], isFalse);

    await container
        .read(permissionStatesProvider.notifier)
        .request(AppPermission.camera);

    final after = container.read(permissionStatesProvider).requireValue;
    expect(after[AppPermission.camera], isTrue);
  });

  test('states_are_read_again_when_the_app_resumes', () async {
    final port = FakePermissions(notificationsGranted: false);
    final fg = _ControlledForeground();
    final container = _container(port, fg);
    final before = await container.read(permissionStatesProvider.future);
    expect(before[AppPermission.notifications], isFalse);

    fg.set(false);
    // The worker grants it in the system settings, then comes back.
    port.notificationsGranted = true;
    fg.set(true);
    await Future<void>.delayed(Duration.zero);

    final after = await container.read(permissionStatesProvider.future);
    expect(after[AppPermission.notifications], isTrue);
  });

  test('a_failing_read_on_resume_keeps_the_previous_states', () async {
    final port = _FlakyPermissions(cameraGranted: false);
    final fg = _ControlledForeground();
    final container = _container(port, fg);
    final before = await container.read(permissionStatesProvider.future);

    fg.set(false);
    port.readsThrow = true;
    // Unawaited on resume: a throw here would be an unhandled zone error,
    // which fails this test.
    fg.set(true);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(permissionStatesProvider).value, before);
  });

  test('a_failing_request_still_reads_the_states_again', () async {
    final port = _FlakyPermissions(cameraGranted: false)..requestThrows = true;
    final container = _container(port, _ControlledForeground());
    await container.read(permissionStatesProvider.future);

    await expectLater(
      container
          .read(permissionStatesProvider.notifier)
          .request(AppPermission.camera),
      throwsA(isA<PlatformException>()),
    );

    final after = container.read(permissionStatesProvider).requireValue;
    expect(after[AppPermission.camera], isTrue);
  });

  group('onboarding pending', () {
    test(
      'onboarding_pending_is_false_and_marked_done_'
      'when_everything_is_already_granted',
      () async {
        final store = RecordingOnboardingStore();
        final container = _onboardingContainer(FakePermissions(), store);

        expect(await _settledPending(container), isFalse);
        expect(store.markDoneCalls, 1);
      },
    );

    test('a_first_access_missing_a_required_permission_is_pending', () async {
      final store = RecordingOnboardingStore();
      final port = FakePermissions(cameraGranted: false);
      final container = _onboardingContainer(port, store);

      expect(await _settledPending(container), isTrue);
      expect(store.markDoneCalls, 0);
    });

    test('a_device_that_already_went_through_it_is_not_pending', () async {
      final store = RecordingOnboardingStore(done: true);
      final port = FakePermissions(cameraGranted: false);
      final container = _onboardingContainer(port, store);

      expect(await _settledPending(container), isFalse);
    });

    test('a_failed_flag_read_never_locks_the_worker_out', () async {
      final port = FakePermissions(cameraGranted: false);
      final container = _onboardingContainer(port, ThrowingOnboardingStore());

      expect(await _settledPending(container), isFalse);
    });

    test('finish_marks_the_flag_and_clears_the_pending_state', () async {
      final store = RecordingOnboardingStore();
      final port = FakePermissions(cameraGranted: false);
      final container = _onboardingContainer(port, store);
      expect(await _settledPending(container), isTrue);

      await container.read(onboardingPendingProvider.notifier).finish();

      expect(container.read(onboardingPendingProvider), isFalse);
      expect(store.markDoneCalls, 1);
    });
  });
}
