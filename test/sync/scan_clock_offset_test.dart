import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/local/sync_meta_store.dart';
import 'package:route_monitor/sync/monotonic_clock.dart';
import 'package:route_monitor/sync/scan_clock_offset.dart';

import '../support/fake_monotonic_clock.dart';
import '../support/in_memory_database.dart';

/// The last sync: the server said 12:00:00 when the device had been up
/// 1 000 s, in boot 7.
final _reference = SyncClockReference(
  serverDate: DateTime.utc(2026, 12, 8, 12),
  elapsedRealtimeMs: 1000000,
  bootCount: 7,
);

MonotonicReading _readingAfter(Duration elapsed, {int? bootCount = 7}) =>
    MonotonicReading(
      elapsedRealtimeMs: 1000000 + elapsed.inMilliseconds,
      bootCount: bootCount,
    );

void main() {
  group('clockOffsetAtScan', () {
    test('a clock set back after the sync shows as the shift applied, even '
        'though the device clock looks right again when the row is sent', () {
      // Ten real minutes after the sync the worker scans with the clock set
      // two hours back: the device says 10:10, the server time is 12:10.
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: _readingAfter(const Duration(minutes: 10)),
        deviceNow: DateTime.utc(2026, 12, 8, 10, 10),
      );

      expect(offset, closeTo(7200, 0.001));
    });

    test('an untouched clock measures the offset the sync measured', () {
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: _readingAfter(const Duration(minutes: 10)),
        deviceNow: DateTime.utc(2026, 12, 8, 12, 9, 57),
      );

      expect(offset, closeTo(3, 0.001));
    });

    test('a reboot since the sync (another boot count) is unknown', () {
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: _readingAfter(const Duration(minutes: 10), bootCount: 8),
        deviceNow: DateTime.utc(2026, 12, 8, 10, 10),
      );

      expect(offset, isNull);
    });

    test('no sync yet is unknown', () {
      final offset = clockOffsetAtScan(
        reference: null,
        reading: _readingAfter(Duration.zero),
        deviceNow: DateTime.utc(2026, 12, 8, 12),
      );

      expect(offset, isNull);
    });

    test('no reading of the boot clock is unknown', () {
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: null,
        deviceNow: DateTime.utc(2026, 12, 8, 12),
      );

      expect(offset, isNull);
    });

    test('a device without a boot count cannot rule out a reboot', () {
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: _readingAfter(Duration.zero, bootCount: null),
        deviceNow: DateTime.utc(2026, 12, 8, 12),
      );

      expect(offset, isNull);
    });

    test('a boot clock behind the reference is unknown, not negative', () {
      final offset = clockOffsetAtScan(
        reference: _reference,
        reading: const MonotonicReading(elapsedRealtimeMs: 5, bootCount: 7),
        deviceNow: DateTime.utc(2026, 12, 8, 12),
      );

      expect(offset, isNull);
    });
  });

  group('ScanClockOffset', () {
    late AppDatabase db;
    late DriftSyncMetaStore meta;
    late FakeMonotonicClock clock;
    late ScanClockOffset probe;

    setUp(() {
      db = inMemoryDatabase();
      addTearDown(db.close);
      meta = DriftSyncMetaStore(db);
      clock = FakeMonotonicClock(elapsedRealtimeMs: 1000000, bootCount: 7);
      probe = ScanClockOffset(syncMeta: meta, clock: clock);
    });

    test('measures against the stored reference and the boot clock', () async {
      await meta.setClockReference(_reference);
      clock.advance(const Duration(minutes: 10));

      final offset = await probe.at(DateTime.utc(2026, 12, 8, 10, 10));

      expect(offset, closeTo(7200, 0.001));
    });

    test('is null before any sync stored a reference', () async {
      expect(await probe.at(DateTime.utc(2026, 12, 8, 12)), isNull);
    });

    test('is null after a reboot', () async {
      await meta.setClockReference(_reference);
      clock.reboot();

      expect(await probe.at(DateTime.utc(2026, 12, 8, 12)), isNull);
    });

    test('a garbled stored reference leaves the offset unknown instead of '
        'failing the scan', () async {
      await db
          .into(db.syncMeta)
          .insertOnConflictUpdate(
            const SyncMetaCompanion(
              key: Value('clock_reference'),
              value: Value('not json'),
            ),
          );

      expect(await probe.at(DateTime.utc(2026, 12, 8, 12)), isNull);
    });
  });
}
