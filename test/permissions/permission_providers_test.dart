import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permission_states.dart';
import 'package:route_monitor/ui/app_foreground.dart';

import '../routing/map_home_fakes.dart';

/// [AppInForeground] driven by the test instead of the lifecycle binding.
class _ControlledForeground extends AppInForeground {
  @override
  bool build() => true;

  // A test double: the call reads as the lifecycle event it simulates.
  // ignore: use_setters_to_change_properties, avoid_positional_boolean_parameters
  void set(bool value) => state = value;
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
}
