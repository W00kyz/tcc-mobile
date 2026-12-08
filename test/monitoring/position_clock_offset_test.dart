import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/local/sync_meta_store.dart';
import 'package:route_monitor/monitoring/location_mode.dart';
import 'package:route_monitor/monitoring/monitoring_api.dart';
import 'package:route_monitor/monitoring/ongoing_notification.dart';
import 'package:route_monitor/monitoring/position_reporter.dart';
import 'package:route_monitor/monitoring/position_source.dart';
import 'package:route_monitor/routing/location_service.dart';
import 'package:route_monitor/sync/monotonic_clock.dart';
import 'package:route_monitor/sync/scan_clock_offset.dart';

import '../routing/map_home_fakes.dart' show InMemorySyncMetaStore;
import '../support/fake_monotonic_clock.dart';

// Each periodic position carries the clock offset measured at its capture,
// the same way a check-in's is measured at its scan: a worker who sets the
// device clock back is caught on every fix, not only on scans.

/// How far back the worker set the device clock after the last sync.
const _shift = Duration(hours: 2);

/// Real time elapsed on the boot clock between the sync and the fix.
const _sinceSync = Duration(minutes: 10);

const _fix = Coordinates(latitude: -7.21, longitude: -35.90);

void main() {
  // The (moved) device clock at the instant the fix is captured.
  final capturedAt = DateTime.utc(2026, 10, 20, 9, 15);
  late InMemorySyncMetaStore meta;
  late FakeMonotonicClock clock;
  late _OffsetRecordingApi api;
  late _OneShotTimer timer;
  late _DrivenPositionSource positions;

  setUp(() {
    meta = InMemorySyncMetaStore();
    clock = FakeMonotonicClock(elapsedRealtimeMs: 1000000, bootCount: 7);
    api = _OffsetRecordingApi();
    timer = _OneShotTimer();
    positions = _DrivenPositionSource();
  });

  /// A sync [_sinceSync] ago on the boot clock, whose server time was
  /// [_shift] ahead of where the device clock now says it is.
  void syncThenSetClockBack() {
    meta.clockReference = SyncClockReference(
      serverDate: capturedAt.add(_shift - _sinceSync),
      elapsedRealtimeMs: 1000000,
      bootCount: 7,
    );
    clock.advance(_sinceSync);
  }

  PositionReporter reporter({MonotonicClock? monotonic, bool probe = true}) =>
      PositionReporter(
        location: const _FixedLocation(),
        positionSource: positions,
        api: api,
        notification: const _SilentNotification(),
        clockOffset: probe
            ? ScanClockOffset(syncMeta: meta, clock: monotonic ?? clock)
            : null,
        now: () => capturedAt,
        createTimer: timer.create,
      );

  test('a timed fix carries the offset measured at its capture', () async {
    syncThenSetClockBack();
    reporter().start('r1');

    await timer.tick();

    expect(api.offsets, [_shift.inSeconds.toDouble()]);
    expect(api.reportedAts, [capturedAt]);
  });

  test('a background-stream fix carries its offset too', () async {
    syncThenSetClockBack();
    reporter().start('r1', mode: LocationMode.background);

    await positions.emit(_fix);

    expect(api.offsets, [_shift.inSeconds.toDouble()]);
  });

  test('the offset is read at the capture, not after the send', () async {
    syncThenSetClockBack();
    // The send takes an hour of real time: an offset measured after it
    // would be an hour larger.
    api.onSend = () => clock.advance(const Duration(hours: 1));
    reporter().start('r1');

    await timer.tick();

    expect(api.offsets, [_shift.inSeconds.toDouble()]);
  });

  test('no sync reference yet sends a null offset', () async {
    reporter().start('r1');

    await timer.tick();

    expect(api.offsets, [null]);
  });

  test('a reboot since the sync sends a null offset', () async {
    syncThenSetClockBack();
    clock.reboot();
    reporter().start('r1');

    await timer.tick();

    expect(api.offsets, [null]);
  });

  test('no clock wired sends a null offset', () async {
    syncThenSetClockBack();
    reporter(probe: false).start('r1');

    await timer.tick();

    expect(api.offsets, [null]);
  });

  test(
    'a failing measurement still sends the fix, with a null offset',
    () async {
      syncThenSetClockBack();
      reporter(monotonic: const _BrokenClock()).start('r1');

      await timer.tick();

      expect(api.offsets, [null]);
    },
  );
}

/// Records the offset and `reported_at` of each fix the reporter posts.
class _OffsetRecordingApi implements MonitoringApi {
  final List<double?> offsets = [];
  final List<DateTime> reportedAts = [];

  /// Runs while the send is in flight (e.g. real time passing).
  void Function()? onSend;

  @override
  Future<void> reportPosition({
    required String routeId,
    required double latitude,
    required double longitude,
    required DateTime reportedAt,
    double? accuracyM,
    double? clientClockOffsetSeconds,
  }) async {
    onSend?.call();
    offsets.add(clientClockOffsetSeconds);
    reportedAts.add(reportedAt);
  }

  @override
  Future<List<AppNotification>> fetchNotifications({int limit = 30}) =>
      throw UnimplementedError();

  @override
  Future<int> unreadCount() => throw UnimplementedError();

  @override
  Future<void> markRead(String id) => throw UnimplementedError();
}

class _FixedLocation implements LocationService {
  const _FixedLocation();

  @override
  Future<Coordinates> getCurrentPosition({
    required LocationPurpose purpose,
  }) async => _fix;
}

class _SilentNotification implements OngoingNotification {
  const _SilentNotification();

  @override
  Future<void> show() async {}

  @override
  Future<void> hide() async {}
}

/// A boot clock whose platform read blows up (not the null "unavailable").
class _BrokenClock implements MonotonicClock {
  const _BrokenClock();

  @override
  Future<MonotonicReading?> read() => throw StateError('channel exploded');
}

/// Captures the periodic callback so a test fires ticks by hand.
class _OneShotTimer {
  void Function(Timer)? _onTick;

  Timer create(Duration interval, void Function(Timer) onTick) {
    _onTick = onTick;
    return _InertTimer();
  }

  /// Fires one tick and lets the async report finish.
  Future<void> tick() async {
    _onTick?.call(_InertTimer());
    await pumpEventQueue();
  }
}

class _InertTimer implements Timer {
  @override
  void cancel() {}

  @override
  bool get isActive => true;

  @override
  int get tick => 0;
}

/// Stands in for the foreground-service fix stream.
class _DrivenPositionSource implements PositionSource {
  final StreamController<Coordinates> _fixes = StreamController<Coordinates>();

  @override
  Stream<Coordinates> watch({required Duration interval}) => _fixes.stream;

  Future<void> emit(Coordinates fix) async {
    _fixes.add(fix);
    await pumpEventQueue();
  }
}
