import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/permissions/permission_states.dart';

import '../routing/map_home_fakes.dart';

void main() {
  test('all_required_granted_ignores_location_always', () {
    final states = {
      AppPermission.location: true,
      AppPermission.camera: true,
      AppPermission.notifications: true,
      AppPermission.locationAlways: false,
    };

    expect(allRequiredGranted(states), isTrue);
    expect(AppPermission.locationAlways.isRequired, isFalse);
  });

  test('all_required_granted_is_false_when_camera_is_missing', () {
    final states = {
      AppPermission.location: true,
      AppPermission.camera: false,
      AppPermission.notifications: true,
      AppPermission.locationAlways: true,
    };

    expect(allRequiredGranted(states), isFalse);
  });

  test('request_location_always_is_refused_without_location', () async {
    final port = FakePermissions(grantsAlways: true, whileInUseGranted: false);

    final granted = await requestPermission(port, AppPermission.locationAlways);

    expect(granted, isFalse);
    expect(port.alwaysRequests, 0);
  });

  test('request_location_always_asks_once_location_is_granted', () async {
    final port = FakePermissions(grantsAlways: true);

    final granted = await requestPermission(port, AppPermission.locationAlways);

    expect(granted, isTrue);
    expect(port.alwaysRequests, 1);
  });

  test('read_permission_states_reports_each_permission', () async {
    final port = FakePermissions(cameraGranted: false);

    final states = await readPermissionStates(port);

    expect(states[AppPermission.location], isTrue);
    expect(states[AppPermission.camera], isFalse);
    expect(states[AppPermission.notifications], isTrue);
    expect(states[AppPermission.locationAlways], isFalse);
  });
}
