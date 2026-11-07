import 'package:route_monitor/monitoring/location_mode.dart';

/// The permissions the app asks the worker for. All but [locationAlways] are
/// needed to work a route; "always" only keeps reporting with the screen off.
enum AppPermission {
  location,
  camera,
  notifications,
  locationAlways;

  /// Whether the app cannot be used without it.
  bool get isRequired => this != AppPermission.locationAlways;
}

/// Whether each [AppPermission] is granted right now.
typedef PermissionStates = Map<AppPermission, bool>;

/// Whether every required permission is granted ("always" is optional).
///
///     if (allRequiredGranted(states)) goToTheApp();
bool allRequiredGranted(PermissionStates states) {
  return AppPermission.values
      .where((permission) => permission.isRequired)
      .every((permission) => states[permission] ?? false);
}

/// Reads the state of every permission from [port], without asking anything.
///
///     final states = await readPermissionStates(port);
Future<PermissionStates> readPermissionStates(PermissionPort port) async {
  return {
    AppPermission.location: await port.isWhileInUseGranted(),
    AppPermission.camera: await port.isCameraGranted(),
    AppPermission.notifications: await port.isNotificationsGranted(),
    AppPermission.locationAlways: await port.isAlwaysGranted(),
  };
}

/// Asks the OS for [permission]; true when granted. "Always" is only asked
/// once "while in use" is granted (the OS refuses it otherwise), so without
/// it this answers false and never calls the port.
///
///     final granted = await requestPermission(port, AppPermission.camera);
Future<bool> requestPermission(
  PermissionPort port,
  AppPermission permission,
) async {
  switch (permission) {
    case AppPermission.location:
      return port.requestWhileInUse();
    case AppPermission.camera:
      return port.requestCamera();
    case AppPermission.notifications:
      return port.requestNotifications();
    case AppPermission.locationAlways:
      if (!await port.isWhileInUseGranted()) return false;
      return port.requestAlways();
  }
}
