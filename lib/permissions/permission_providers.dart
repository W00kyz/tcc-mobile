import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:route_monitor/execution/execution_providers.dart';
import 'package:route_monitor/local/onboarding_store.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/onboarding_store.dart';
import 'package:route_monitor/permissions/permission_states.dart';
import 'package:route_monitor/ui/app_foreground.dart';

final onboardingStoreProvider = Provider<OnboardingStore>(
  (ref) => DriftOnboardingStore(ref.watch(appDatabaseProvider)),
);

/// The state of each permission, read from the OS. Asking one re-reads all;
/// so does coming back to the foreground, since the worker may have changed
/// them in the system settings meanwhile.
///
///     final states = ref.watch(permissionStatesProvider).value;
///     await ref.read(permissionStatesProvider.notifier).request(
///       AppPermission.camera,
///     );
final permissionStatesProvider =
    AsyncNotifierProvider<PermissionStatesNotifier, PermissionStates>(
      PermissionStatesNotifier.new,
    );

class PermissionStatesNotifier extends AsyncNotifier<PermissionStates> {
  @override
  Future<PermissionStates> build() {
    ref.listen(appInForegroundProvider, (previous, visible) {
      if (visible && previous == false) unawaited(refresh());
    });
    return readPermissionStates(ref.watch(permissionPortProvider));
  }

  /// Asks the OS for [permission], then reads every state again.
  Future<void> request(AppPermission permission) async {
    await requestPermission(ref.read(permissionPortProvider), permission);
    await refresh();
  }

  /// Reads every state again from the OS.
  Future<void> refresh() async {
    final states = await readPermissionStates(ref.read(permissionPortProvider));
    state = AsyncData(states);
  }
}
