import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/routing/live_approach.dart'
    show workerPositionProvider;
import 'package:route_monitor/routing/location_service.dart';
import 'package:route_monitor/routing/route_providers.dart' show myDayProvider;
import 'package:route_monitor/ui/app_foreground.dart';

/// The device side of "is the worker sharing the location": the permission and
/// the location service, plus the position stream the map dot follows. A seam
/// so tests never reach the real GPS (a thin interface over Geolocator).
///
///     final sharing = await ref.read(locationPresenceProvider).isSharing();
abstract class LocationPresence {
  /// True when the permission is whileInUse or always and the service is on.
  Future<bool> isSharing();

  /// Fires when the device's location service is switched on or off.
  Stream<void> get changes;

  /// The `tracking` position stream: medium accuracy, 25 m distance filter.
  Stream<Coordinates> positions();
}

// Real implementation. Only exercisable on a physical Android device (like
// GeolocatorLocationService), so no unit test covers it.
class GeolocatorLocationPresence implements LocationPresence {
  @override
  Future<bool> isSharing() async {
    final permission = await Geolocator.checkPermission();
    final granted =
        permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
    return granted && await Geolocator.isLocationServiceEnabled();
  }

  @override
  Stream<void> get changes => Geolocator.getServiceStatusStream();

  @override
  Stream<Coordinates> positions() =>
      Geolocator.getPositionStream(
        locationSettings: locationSettingsFor(LocationPurpose.tracking),
      ).map(
        (position) => Coordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
      );
}

final locationPresenceProvider = Provider<LocationPresence>(
  (ref) => GeolocatorLocationPresence(),
);

/// Whether the location is being shared: read when created, at every service
/// change and again when the app returns to the foreground — the permission
/// can change in the system settings while the app is away.
///
///     final sharing = ref.watch(locationSharingProvider).value ?? false;
final locationSharingProvider = StreamProvider<bool>((ref) {
  final presence = ref.watch(locationPresenceProvider);
  // Watched so a resume re-runs the provider and reads the permission again.
  ref.watch(appInForegroundProvider);
  final controller = StreamController<bool>();
  Future<void> emit() async {
    final sharing = await _readSharing(presence);
    if (ref.mounted && !controller.isClosed) controller.add(sharing);
  }

  final subscription = presence.changes.listen(
    (_) => unawaited(emit()),
    // INTENTIONAL: a status stream failure is dropped; the next change or
    // resume reads the state again.
    onError: (_) {},
  );
  ref.onDispose(() {
    unawaited(subscription.cancel());
    unawaited(controller.close());
  });
  unawaited(emit());
  return controller.stream;
});

/// [LocationPresence.isSharing], with a failed read (the permission plugin
/// throwing) as "not sharing": the safe side, the map just stays unlocated.
Future<bool> _readSharing(LocationPresence presence) async {
  try {
    return await presence.isSharing();
    // Deliberately broad: any failure of the platform read means "no".
    // ignore: avoid_catches_without_on_clauses
  } catch (_) {
    return false;
  }
}

/// Moves the worker's dot with the device while the location is shared, the
/// app is in the foreground and the route is not in progress — then the
/// position reporter already feeds it from its own fixes (no second GPU
/// loop). Clears the dot whenever sharing is off: when it turns off while
/// watched, and when it was already off as the feed starts (a fix left over
/// from before the home was away). Watch it from the home.
///
/// Auto-disposing: once the home is gone (a logout redirect, say) the GPS
/// subscription goes with it, instead of running on with no session.
///
///     ref.watch(workerPositionFeedProvider);
final Provider<void> workerPositionFeedProvider = Provider.autoDispose<void>((
  ref,
) {
  final sharing = _clearDotWhenUnshared(ref);
  final foreground = ref.watch(appInForegroundProvider);
  final inProgress = ref.watch(
    myDayProvider.select((day) => day.value?.route?.status == 'IN_PROGRESS'),
  );
  if (sharing != true || !foreground || inProgress) return;
  final subscription = ref
      .read(locationPresenceProvider)
      .positions()
      .listen(
        (fix) => _moveDot(ref, fix),
        // INTENTIONAL: Geolocator errors the stream when the GPS is switched
        // off mid-stream (LocationServiceDisabledException); the sharing
        // provider already clears the dot, so the error needs no handling.
        onError: (_) {},
      );
  ref.onDispose(subscription.cancel);
});

void _moveDot(Ref ref, Coordinates fix) {
  if (!ref.mounted) return;
  ref
      .read(workerPositionProvider.notifier)
      .update(LatLng(fix.latitude, fix.longitude));
}

/// Watches the sharing state and wipes the dot while it is off; returns it
/// (null while still unknown, when nothing is wiped). Two paths, neither a
/// write in the provider's build — Riverpod forbids that: the listener, for a
/// change to false, and a microtask, for a value that is already false when
/// the feed starts (the listener only fires on changes).
bool? _clearDotWhenUnshared(Ref ref) {
  void clear() => ref.read(workerPositionProvider.notifier).clear();
  ref.listen<AsyncValue<bool>>(locationSharingProvider, (_, next) {
    if (next.value == false) clear();
  });
  final sharing = ref.watch(locationSharingProvider).value;
  if (sharing == false) {
    scheduleMicrotask(() {
      if (ref.mounted) clear();
    });
  }
  return sharing;
}
