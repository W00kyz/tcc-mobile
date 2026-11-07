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

  /// Asks the OS for [permission], then reads every state again — also when
  /// the request fails (the plugin throwing), which the caller still sees.
  Future<void> request(AppPermission permission) async {
    try {
      await requestPermission(ref.read(permissionPortProvider), permission);
    } finally {
      await refresh();
    }
  }

  /// Reads every state again from the OS. A failed read (the plugin
  /// throwing) keeps the state as it was: refresh runs unawaited on resume,
  /// so a throw would be an unhandled zone error. With no state yet, the
  /// first read (the build) is still in flight or already holds its own
  /// error, so nothing is set here either.
  Future<void> refresh() async {
    try {
      final states = await readPermissionStates(
        ref.read(permissionPortProvider),
      );
      if (ref.mounted) state = AsyncData(states);
      // Deliberately broad: any failure of the platform read means "keep".
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return;
    }
  }
}

/// Whether the router must hold the worker on the permissions onboarding.
/// Starts false and settles once the device flag and the OS states are read:
/// pending only on a first access still missing a required permission.
///
///     final pending = ref.watch(onboardingPendingProvider);
///     await ref.read(onboardingPendingProvider.notifier).finish();
final onboardingPendingProvider = NotifierProvider<OnboardingPending, bool>(
  OnboardingPending.new,
);

class OnboardingPending extends Notifier<bool> {
  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  /// Marks the onboarding done and lets the worker through. The flag is
  /// best effort: a failed write still releases the worker, who at worst sees
  /// the screen again on the next start.
  ///
  ///     await ref.read(onboardingPendingProvider.notifier).finish();
  Future<void> finish() async {
    try {
      await ref.read(onboardingStoreProvider).markDone();
    } on Object {
      // INTENTIONAL: swallowed — the worker granted what is required; a
      // lost flag only costs showing this screen once more.
    }
    if (ref.mounted) state = false;
  }

  Future<void> _load() async {
    final pending = await _readPending();
    if (ref.mounted) state = pending;
  }

  Future<bool> _readPending() async {
    try {
      final store = ref.read(onboardingStoreProvider);
      if (await store.isDone()) return false;
      final states = await readPermissionStates(
        ref.read(permissionPortProvider),
      );
      if (!allRequiredGranted(states)) return true;
      // Installs from before this screen already granted everything: never
      // show it to them.
      await store.markDone();
      return false;
    } on Object {
      // IMPORTANT: a failed read (SQLite, or the permission plugin throwing)
      // must never lock the worker out of the whole app — the gate opens and
      // each screen still asks for what it needs on use.
      return false;
    }
  }
}
