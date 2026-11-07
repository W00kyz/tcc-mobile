import 'dart:async';

import 'package:route_monitor/routing/location_presence.dart';
import 'package:route_monitor/routing/location_service.dart';

/// Controllable [LocationPresence] double: set [sharing] to steer
/// [isSharing], call [emitServiceChange] and [emitPosition] to drive the
/// streams the way the device would. [positionListens] counts the
/// listeners to [positions] (a broadcast stream: 1 while any is open).
class FakeLocationPresence implements LocationPresence {
  FakeLocationPresence({this.sharing = false});

  bool sharing;

  int positionListens = 0;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  late final StreamController<Coordinates> _positions =
      StreamController<Coordinates>.broadcast(
        onListen: () => positionListens++,
        onCancel: () => positionListens--,
      );

  @override
  Future<bool> isSharing() async => sharing;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<Coordinates> positions() => _positions.stream;

  /// The location service was switched on or off.
  void emitServiceChange() => _changes.add(null);

  /// The device moved to ([latitude], [longitude]).
  void emitPosition(double latitude, double longitude) =>
      _positions.add(Coordinates(latitude: latitude, longitude: longitude));

  Future<void> dispose() async {
    await _changes.close();
    await _positions.close();
  }
}
