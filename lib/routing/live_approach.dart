// The tracker's constructor forwards public named params to private fields,
// so tests inject fakes by a public name (same idiom as position_reporter).
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart' show immutable;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show NotifierProviderFamily;
import 'package:latlong2/latlong.dart';
import 'package:route_monitor/auth/auth_providers.dart' show buildSessionDio;
import 'package:route_monitor/execution/room_resolution.dart'
    show haversineMeters;
import 'package:route_monitor/routing/approach_api.dart';
import 'package:route_monitor/routing/building_card_model.dart';
import 'package:route_monitor/routing/path_progress.dart';
import 'package:route_monitor/routing/route_repository.dart';

/// The worker's last known position: the "Minha posição" read and every fix
/// the position reporter takes while the route is in progress. Null until
/// the first one — and then the map draws exactly as it did without it.
///
///     ref.read(workerPositionProvider.notifier).update(LatLng(-7.21, -35.9));
final workerPositionProvider = NotifierProvider<WorkerPosition, LatLng?>(
  WorkerPosition.new,
);

class WorkerPosition extends Notifier<LatLng?> {
  @override
  LatLng? build() => null;

  // A method, not a setter: reads as the action it is at the call site.
  // ignore: use_setters_to_change_properties
  void update(LatLng position) => state = position;

  /// Drops the dot: the location is no longer shared.
  void clear() => state = null;
}

/// The stop the live first leg walks to: the card's "Próxima parada" (the
/// first PENDING stop of the batch, in route order — never reordered here).
/// A provider family key, so compared by value.
@immutable
class ApproachTarget {
  const ApproachTarget({required this.stopId, required this.position});

  final String stopId;

  /// The stop's own coordinates: where a straight fallback line ends.
  final LatLng position;

  @override
  bool operator ==(Object other) =>
      other is ApproachTarget &&
      other.stopId == stopId &&
      other.position == position;

  @override
  int get hashCode => Object.hash(stopId, position);
}

/// What the map draws from the worker to the next stop: the street path, or
/// a straight hop flagged [approximate] (drawn dashed) when offline or when
/// the server could not route it.
class LiveApproach {
  const LiveApproach({
    required this.points,
    required this.approximate,
    this.destination,
  });

  /// Worker first, in `LatLng(lat, lng)` order.
  final List<LatLng> points;
  final bool approximate;

  /// The stop itself. OSRM snaps both ends of a street path to the nearest
  /// mapped road, so [points] may stop short of it; the map bridges that gap
  /// on foot. Null when unknown.
  final LatLng? destination;
}

/// Decides when to ask the server for the live first leg, and what to draw
/// meanwhile. Pure Dart over an injected [ApproachApi] and clock, so the
/// throttling is testable without a widget or a timer.
///
/// A fetch is due on the first position, then only when the worker moved
/// more than [minMoveM] since the last fetch and at least [minInterval] has
/// passed. A new next stop means a new tracker (one per [ApproachTarget]).
///
///     final tracker = ApproachTracker(api: api, target: target);
///     final now = tracker.current(here); // draw this right away
///     if (tracker.isDue(here)) draw(await tracker.fetch(here));
class ApproachTracker {
  ApproachTracker({
    required ApproachApi api,
    required this.target,
    DateTime Function() now = DateTime.now,
  }) : _api = api,
       _now = now;

  static const double minMoveM = 25;
  static const Duration minInterval = Duration(seconds: 15);

  /// After a failed answer the street path is still missing, so the next try
  /// comes sooner and without waiting for the worker to move: [retryInterval]
  /// after the first failure, doubling each time up to [retryCap].
  static const Duration retryInterval = Duration(seconds: 5);
  static const Duration retryCap = Duration(seconds: 60);

  final ApproachApi _api;
  final DateTime Function() _now;
  final ApproachTarget target;

  LiveApproach? _lastGood;
  LatLng? _fetchedFrom;
  DateTime? _fetchedAt;
  bool _inFlight = false;
  bool _lastFailed = false;
  int _failures = 0;

  /// An answer is on its way: another request would only race it.
  bool get busy => _inFlight;

  /// How long to wait before asking again after a failed answer; null while
  /// the last answer was good. Doubles with every failure in a row (5, 10,
  /// 20, 40, 60 s) so a worker without network is not asked every 5 s.
  Duration? get retryIn {
    if (!_lastFailed) return null;
    final doubled = retryInterval * (1 << (_failures - 1).clamp(0, 10));
    return doubled > retryCap ? retryCap : doubled;
  }

  /// What to draw right now: the last street path, cut to where the worker
  /// stands on it. Null until the first answer — the map then keeps the
  /// server's own leg rather than a straight hop that is only a guess. After
  /// an answer that gave no street path at all, a straight hop from
  /// [position].
  LiveApproach? current(LatLng position) {
    final good = _lastGood;
    if (good != null) return _ahead(good, position);
    return _lastFailed ? _straightFrom(position) : null;
  }

  bool isDue(LatLng position) {
    final from = _fetchedFrom;
    final at = _fetchedAt;
    if (_inFlight) return false;
    if (from == null || at == null) return true;
    final waited = _now().difference(at);
    final retry = retryIn;
    if (retry != null) return waited >= retry;
    if (waited < minInterval) return false;
    return _metersBetween(from, position) > minMoveM;
  }

  /// Asks the server from [position]. A street path that ends at [target]
  /// becomes the last good one; anything else — offline, 503, 204, or the
  /// server's next stop not yet the app's (an unsynced check-out) — keeps
  /// the last good path, or falls back to a straight hop.
  Future<LiveApproach> fetch(LatLng position) async {
    _inFlight = true;
    _fetchedFrom = position;
    _fetchedAt = _now();
    final leg = await _tryFetch(position);
    _inFlight = false;
    if (leg == null || !_reachesTarget(leg)) {
      _lastFailed = true;
      _failures++;
      return current(position) ?? _straightFrom(position);
    }
    _lastFailed = false;
    _failures = 0;
    return _lastGood = LiveApproach(
      points: leg.points,
      approximate: false,
      destination: target.position,
    );
  }

  Future<ApproachLeg?> _tryFetch(LatLng position) async {
    try {
      return await _api.fetchApproach(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } on Object {
      // Deliberately broad: any failure means "no street path now", drawn
      // as a dashed line — never a crash on the map.
      return null;
    }
  }

  bool _reachesTarget(ApproachLeg leg) =>
      leg.routeStopId == target.stopId && leg.points.length >= 2;

  LiveApproach _ahead(LiveApproach good, LatLng position) {
    final points = trimToProgress(good.points, position);
    if (identical(points, good.points)) return good;
    return LiveApproach(
      points: points,
      approximate: false,
      destination: good.destination,
    );
  }

  LiveApproach _straightFrom(LatLng position) =>
      LiveApproach(points: [position, target.position], approximate: true);
}

double _metersBetween(LatLng a, LatLng b) =>
    haversineMeters(a.latitude, a.longitude, b.latitude, b.longitude);

/// The live first leg to the day's next task, for a widget that draws it:
/// null without a worker position (the map draws as it always did) or
/// without a next task. The next task is the day model's — it knows the
/// local stamps and impediments the server has not heard of yet.
///
///     final approach = watchLiveApproach(ref, route, buildings);
LiveApproach? watchLiveApproach(
  WidgetRef ref,
  RouteSummary route,
  List<DayBuilding> buildings,
) {
  final position = ref.watch(workerPositionProvider);
  final nextId = nextTaskStopId(buildings);
  if (position == null || nextId == null) return null;
  final stop = route.stops.firstWhere((s) => s.id == nextId);
  final target = ApproachTarget(
    stopId: stop.id,
    position: LatLng(stop.latitude, stop.longitude),
  );
  return ref.watch(liveApproachProvider(target));
}

final approachApiProvider = Provider<ApproachApi>(
  (ref) => DioApproachApi(buildSessionDio(ref)),
);

/// Test seam for the tracker's clock.
final approachClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// The live first leg to [ApproachTarget]: null while there is no worker
/// position; otherwise what [ApproachTracker] says to draw, refreshed as the
/// position moves. Auto-disposed, so the next stop changing starts over with
/// a fresh fetch.
///
///     final approach = ref.watch(liveApproachProvider(target));
final NotifierProviderFamily<
  LiveApproachNotifier,
  LiveApproach?,
  ApproachTarget
>
liveApproachProvider = NotifierProvider.autoDispose
    .family<LiveApproachNotifier, LiveApproach?, ApproachTarget>(
      LiveApproachNotifier.new,
    );

class LiveApproachNotifier extends Notifier<LiveApproach?> {
  LiveApproachNotifier(this._target);

  final ApproachTarget _target;
  late ApproachTracker _tracker;

  /// Asks again after a failed answer even if the worker never moves: the
  /// server may simply not have heard of this device's last impediment yet
  /// (its "next stop" is then another one and the path is refused).
  Timer? _retry;

  @override
  LiveApproach? build() {
    _tracker = ApproachTracker(
      api: ref.read(approachApiProvider),
      target: _target,
      now: ref.read(approachClockProvider),
    );
    // Listened, not watched: a new position must not rebuild this notifier
    // and lose the tracker's throttle and last good path.
    ref
      ..onDispose(() => _retry?.cancel())
      ..listen<LatLng?>(workerPositionProvider, (_, position) {
        if (position != null) _follow(position);
      });
    final position = ref.read(workerPositionProvider);
    if (position == null) return null;
    scheduleMicrotask(() => _follow(position));
    return _tracker.current(position);
  }

  void _follow(LatLng position) {
    if (!ref.mounted) return;
    state = _tracker.current(position);
    if (!_tracker.isDue(position)) return;
    _fetchFrom(position);
  }

  void _fetchFrom(LatLng position) {
    unawaited(
      _tracker.fetch(position).then((approach) {
        if (!ref.mounted) return;
        state = approach;
        _retryIfMissing();
      }),
    );
  }

  /// The timer, not the position feed, is what asks again: the retry must
  /// happen whether or not the worker moved.
  void _retryIfMissing() {
    _retry?.cancel();
    final wait = _tracker.retryIn;
    if (wait == null) return;
    _retry = Timer(wait, () {
      final position = ref.read(workerPositionProvider);
      if (!ref.mounted || position == null || _tracker.busy) return;
      _fetchFrom(position);
    });
  }
}
