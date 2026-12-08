import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/execution/evidence_api.dart';
import 'package:route_monitor/execution/execution_api.dart';
import 'package:route_monitor/execution/execution_repository.dart';
import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/local/day_log_store.dart';
import 'package:route_monitor/local/local_write_store.dart';
import 'package:route_monitor/local/stop_progress_store.dart';
import 'package:route_monitor/local/sync_meta_store.dart';
import 'package:route_monitor/routing/location_service.dart' show Coordinates;
import 'package:route_monitor/sync/outbox_row_sender.dart';
import 'package:route_monitor/sync/scan_clock_offset.dart';

import '../routing/map_home_fakes.dart' show RecordingSyncWorker;
import '../support/fake_monotonic_clock.dart';
import '../support/in_memory_database.dart';

// The clock offset a scan or completion is queued with is measured at the
// scan, so a worker who sets the clock back offline and restores it before
// syncing is still caught (the offset stored at the last send is ~0 then).

/// Records the offset each check-in reaches the server with.
class _RecordingExecutionApi implements ExecutionApi {
  final List<double?> checkInOffsets = [];

  @override
  Future<({CheckInResult result, DateTime? serverDate})> checkIn({
    required String executionId,
    required String qrPayload,
    required DateTime scannedAt,
    required String idempotencyKey,
    double? latitude,
    double? longitude,
    String? routeStopId,
    double? clientClockOffsetSeconds,
  }) async {
    checkInOffsets.add(clientClockOffsetSeconds);
    return (
      result: CheckInResult(
        routeStopId: routeStopId!,
        executionId: executionId,
        geoValidation: 'INSIDE',
        flags: const [],
      ),
      serverDate: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoEvidenceApi implements EvidenceApi {
  const _NoEvidenceApi();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// How far back the worker set the device clock after the last sync.
const _shift = Duration(hours: 2);

void main() {
  late AppDatabase db;
  late DriftLocalWriteStore store;
  late DriftStopProgressStore progress;
  late DriftSyncMetaStore meta;
  late FakeMonotonicClock clock;

  setUp(() {
    db = inMemoryDatabase();
    addTearDown(db.close);
    store = DriftLocalWriteStore(db);
    progress = DriftStopProgressStore(db);
    meta = DriftSyncMetaStore(db);
    clock = FakeMonotonicClock(elapsedRealtimeMs: 1000000, bootCount: 7);
  });

  ExecutionRepository repositoryWith({ScanClockOffset? probe}) =>
      ExecutionRepository(
        store,
        progress,
        RecordingSyncWorker(),
        database: db,
        dayLog: DriftDayLogStore(db),
        scanClockOffset: probe,
      );

  ExecutionRepository measuring() => repositoryWith(
    probe: ScanClockOffset(syncMeta: meta, clock: clock),
  );

  /// A sync ten real minutes ago, then the clock moved back by [_shift]:
  /// the test's `DateTime.now()` plays the moved clock, so the server time
  /// ten minutes after the sync is `now + _shift`.
  Future<void> syncThenSetClockBack() async {
    const sinceSync = Duration(minutes: 10);
    await meta.setClockReference(
      SyncClockReference(
        serverDate: DateTime.now().toUtc().add(_shift - sinceSync),
        elapsedRealtimeMs: 1000000,
        bootCount: 7,
      ),
    );
    clock.advance(sinceSync);
    // The send that set this reference measured a clean clock.
    await meta.setClockOffsetSeconds(0);
  }

  Future<Map<String, dynamic>> onlyPayload() async =>
      (await store.unsyncedForRoute('r1')).single.payload;

  test('a check-in made with the clock set back queues the shift, and the '
      'sender delivers it even after the clock was restored', () async {
    await syncThenSetClockBack();

    await measuring().checkIn(
      routeId: 'r1',
      routeStopId: 's1',
      qrPayload: 'v1.floor.1.sig',
    );

    final row = (await store.unsyncedForRoute('r1')).single;
    final queued = row.payload['client_clock_offset_seconds'] as double;
    expect(queued, closeTo(_shift.inSeconds, 1));
    final api = _RecordingExecutionApi();
    await OutboxRowSender(
      executionApi: api,
      evidenceApi: const _NoEvidenceApi(),
      stopProgress: progress,
      syncMeta: meta,
    ).send(row);
    expect(api.checkInOffsets.single, closeTo(_shift.inSeconds, 1));
  });

  test('a check-out queues the offset at its scan', () async {
    await syncThenSetClockBack();

    await measuring().checkOut(
      routeId: 'r1',
      routeStopId: 's1',
      qrPayload: 'v1.floor.1.sig',
    );

    final offset = (await onlyPayload())['client_clock_offset_seconds'];
    expect(offset as double, closeTo(_shift.inSeconds, 1));
  });

  test('a location completion queues the offset at its tap', () async {
    await syncThenSetClockBack();

    await measuring().concludeByLocation(
      routeId: 'r1',
      routeStopId: 's1',
      fix: const Coordinates(latitude: -7.2151, longitude: -35.9152),
    );

    final offset = (await onlyPayload())['client_clock_offset_seconds'];
    expect(offset as double, closeTo(_shift.inSeconds, 1));
  });

  test('a reboot since the sync queues the offset as unknown', () async {
    await syncThenSetClockBack();
    clock.reboot();

    await measuring().checkIn(
      routeId: 'r1',
      routeStopId: 's1',
      qrPayload: 'v1.floor.1.sig',
    );

    final payload = await onlyPayload();
    expect(payload.containsKey('client_clock_offset_seconds'), isTrue);
    expect(payload['client_clock_offset_seconds'], isNull);
  });

  test('a scan before any sync queues the offset as unknown', () async {
    await measuring().checkIn(
      routeId: 'r1',
      routeStopId: 's1',
      qrPayload: 'v1.floor.1.sig',
    );

    final payload = await onlyPayload();
    expect(payload.containsKey('client_clock_offset_seconds'), isTrue);
    expect(payload['client_clock_offset_seconds'], isNull);
  });

  test('without a ScanClockOffset nothing is queued, so the sender keeps '
      'the stored offset', () async {
    await syncThenSetClockBack();

    await repositoryWith().checkIn(
      routeId: 'r1',
      routeStopId: 's1',
      qrPayload: 'v1.floor.1.sig',
    );

    expect(
      (await onlyPayload()).containsKey('client_clock_offset_seconds'),
      isFalse,
    );
  });
}
