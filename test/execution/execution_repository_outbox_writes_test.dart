import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/execution/evidence_api.dart';
import 'package:route_monitor/execution/execution_api.dart';
import 'package:route_monitor/execution/execution_repository.dart';
import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/local/local_write_store.dart';
import 'package:route_monitor/local/stop_progress_store.dart';
import 'package:route_monitor/local/sync_meta_store.dart';
import 'package:route_monitor/sync/outbox_row_sender.dart';

import '../routing/map_home_fakes.dart' show RecordingSyncWorker;
import '../support/fake_day_log_store.dart';
import '../support/in_memory_database.dart';

// Regressions for two outbox writes, against the real Drift database:
// - an impediment carries one idempotency key, resent unchanged, and a
//   second report of the same thing (a double tap) queues nothing;
// - a check-in queues its row and marks its stop IN_PROGRESS atomically.

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// Records the key each impediment send carries.
class _ImpedimentKeyRecorder implements ExecutionApi {
  final List<String?> keys = [];

  @override
  Future<void> reportImpediment({
    required String routeId,
    required String? routeStopId,
    required String scope,
    required String reason,
    required DateTime reportedAt,
    String? note,
    String? idempotencyKey,
  }) async => keys.add(idempotencyKey);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoEvidenceApi implements EvidenceApi {
  const _NoEvidenceApi();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Marks the stop IN_PROGRESS for real, then fails: the outbox row written
/// before it must be rolled back with it.
class _WritesThenThrowsProgress extends DriftStopProgressStore {
  _WritesThenThrowsProgress(super._db);

  @override
  Future<void> upsertInProgress(String routeStopId, String executionId) async {
    await super.upsertInProgress(routeStopId, executionId);
    throw Exception('fails after the progress write of "$routeStopId"');
  }
}

/// Fails before writing anything.
class _ThrowingProgress extends DriftStopProgressStore {
  _ThrowingProgress(super._db);

  @override
  Future<void> upsertInProgress(String routeStopId, String executionId) =>
      throw Exception('disk full on "$routeStopId"');
}

void main() {
  late AppDatabase db;
  late DriftLocalWriteStore store;
  late DriftStopProgressStore progress;
  late RecordingSyncWorker syncWorker;

  setUp(() {
    db = inMemoryDatabase();
    addTearDown(db.close);
    store = DriftLocalWriteStore(db);
    progress = DriftStopProgressStore(db);
    syncWorker = RecordingSyncWorker();
  });

  ExecutionRepository repositoryWith([StopProgressStore? stopProgress]) =>
      ExecutionRepository(
        store,
        stopProgress ?? progress,
        syncWorker,
        database: db,
        dayLog: RecordingDayLogStore(),
      );

  OutboxRowSender senderWith(ExecutionApi api) => OutboxRowSender(
    executionApi: api,
    evidenceApi: const _NoEvidenceApi(),
    stopProgress: progress,
    syncMeta: DriftSyncMetaStore(db),
  );

  Future<List<PendingOperationRow>> impediments() async => [
    for (final row in await store.unsyncedForRoute('r1'))
      if (row.kind == PendingOpKind.impediment) row,
  ];

  Future<void> reportStop(ExecutionRepository repository, String stopId) =>
      repository.reportImpediment(
        routeId: 'r1',
        routeStopId: stopId,
        scope: 'STOP',
        reason: 'ACCESS_BLOCKED',
      );

  group('impediment idempotency', () {
    test('the queued impediment carries a UUID key, the row id', () async {
      await reportStop(repositoryWith(), 's1');

      final row = (await impediments()).single;
      expect(row.payload['idempotency_key'], matches(_uuidV4));
      expect(row.payload['idempotency_key'], row.id);
    });

    test('every resend of the row carries the same key', () async {
      await reportStop(repositoryWith(), 's1');
      final row = (await impediments()).single;
      final api = _ImpedimentKeyRecorder();

      await senderWith(api).send(row);
      await senderWith(api).send(row);

      expect(api.keys, [row.id, row.id]);
    });

    test('LEGACY: a row queued without a key goes out without one', () async {
      await store.enqueue(
        id: 'old-row',
        kind: PendingOpKind.impediment,
        routeId: 'r1',
        payload: {
          'route_id': 'r1',
          'route_stop_id': 's1',
          'scope': 'STOP',
          'reason': 'OTHER',
          'note': null,
          'reported_at': '2026-12-01T10:00:00.000Z',
        },
      );
      final api = _ImpedimentKeyRecorder();

      await senderWith(api).send((await impediments()).single);

      expect(api.keys, [null]);
    });

    test('a second report of the same stop queues nothing', () async {
      final repository = repositoryWith();

      await reportStop(repository, 's1');
      await reportStop(repository, 's1');

      expect(await impediments(), hasLength(1));
    });

    test('two simultaneous reports of the same stop queue one row', () async {
      final repository = repositoryWith();

      await Future.wait([
        reportStop(repository, 's1'),
        reportStop(repository, 's1'),
      ]);

      expect(await impediments(), hasLength(1));
    });

    test('a delivered impediment still blocks a second one', () async {
      final repository = repositoryWith();
      await reportStop(repository, 's1');
      await store.markSynced((await impediments()).single.id);

      await reportStop(repository, 's1');

      expect(await impediments(), isEmpty);
      final all = await db.select(db.pendingOperations).get();
      expect(all, hasLength(1));
    });

    test('another stop of the route is still reported', () async {
      final repository = repositoryWith();

      await reportStop(repository, 's1');
      await reportStop(repository, 's2');

      expect(
        (await impediments()).map((row) => row.payload['route_stop_id']),
        ['s1', 's2'],
      );
    });

    test('a second ROUTE_REMAINDER of the route queues nothing', () async {
      final repository = repositoryWith();
      for (var i = 0; i < 2; i++) {
        await repository.reportImpediment(
          routeId: 'r1',
          routeStopId: null,
          scope: 'ROUTE_REMAINDER',
          reason: 'HEALTH_ISSUE',
        );
      }

      expect(await impediments(), hasLength(1));
    });

    test('impedeTask twice on the same task queues one row', () async {
      final repository = repositoryWith();
      for (var i = 0; i < 2; i++) {
        await repository.impedeTask(
          routeId: 'r1',
          routeStopId: 's1',
          reason: 'OTHER',
        );
      }

      expect(await impediments(), hasLength(1));
    });
  });

  group('check-in atomicity', () {
    test('a failure after the progress write leaves neither write', () async {
      await expectLater(
        repositoryWith(_WritesThenThrowsProgress(db)).checkIn(
          routeId: 'r1',
          routeStopId: 's1',
          qrPayload: 'v1.floor.1.sig',
        ),
        throwsException,
      );

      expect(await store.unsyncedForRoute('r1'), isEmpty);
      expect(await progress.progressFor('s1'), isNull);
      expect(syncWorker.syncedRoutes, isEmpty);
    });

    test('a progress write that fails rolls the queued row back', () async {
      await expectLater(
        repositoryWith(_ThrowingProgress(db)).checkIn(
          routeId: 'r1',
          routeStopId: 's1',
          qrPayload: 'v1.floor.1.sig',
        ),
        throwsException,
      );

      expect(await store.unsyncedForRoute('r1'), isEmpty);
    });

    test('a successful check-in lands both writes', () async {
      final executionId = await repositoryWith().checkIn(
        routeId: 'r1',
        routeStopId: 's1',
        qrPayload: 'v1.floor.1.sig',
      );

      final row = (await store.unsyncedForRoute('r1')).single;
      expect(row.payload['execution_id'], executionId);
      final entry = (await progress.progressFor('s1'))!;
      expect(entry.status, StopLocalStatus.inProgress);
      expect(entry.executionId, executionId);
      expect(syncWorker.syncedRoutes, ['r1']);
    });
  });
}
