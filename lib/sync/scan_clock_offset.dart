import 'package:route_monitor/local/sync_meta_store.dart';
import 'package:route_monitor/sync/monotonic_clock.dart';

/// The payload key a check-in, check-out or location completion carries its
/// scan-time clock offset under. Present (even as null) on every row queued
/// by this build; `OutboxRowSender` falls back to the stored offset only for
/// a row without it (queued by an older build).
const clientClockOffsetKey = 'client_clock_offset_seconds';

/// The device clock's offset (server minus device, in seconds) at the
/// instant [deviceNow] — read when the reading [reading] was taken — measured
/// against [reference], the last successful sync.
///
/// IMPORTANT: the elapsed time comes from the boot-relative clock, never from
/// the wall clock, so a worker who moves the clock back offline, scans, and
/// moves it forward again before syncing is caught: the offset shows the
/// shift at the scan, not the (restored) clock at the next send.
///
/// Null — unknown, never a guess — when there is no sync yet, no reading, a
/// boot count is missing, or the device rebooted since the sync
/// (`elapsedRealtime` restarted, so the elapsed time is lost).
///
///     clockOffsetAtScan(reference: ref, reading: now, deviceNow: scannedAt);
double? clockOffsetAtScan({
  required SyncClockReference? reference,
  required MonotonicReading? reading,
  required DateTime deviceNow,
}) {
  if (reference == null || reading == null) return null;
  final bootCount = reading.bootCount;
  if (bootCount == null || bootCount != reference.bootCount) return null;
  final elapsedMs = reading.elapsedRealtimeMs - reference.elapsedRealtimeMs;
  // Impossible within one boot: a bad reference, not a measurement.
  if (elapsedMs < 0) return null;
  final serverNowMs = reference.serverDate.millisecondsSinceEpoch + elapsedMs;
  return (serverNowMs - deviceNow.millisecondsSinceEpoch) / 1000.0;
}

/// What a successful send learned, stored for later: the offset at
/// [deviceNow] (the fallback for rows queued by older builds) and, given a
/// boot-clock [reading] taken at the same instant, the reference
/// [clockOffsetAtScan] measures later scans against.
///
///     await recordSyncClock(meta, serverDate: d, deviceNow: now, reading: r);
Future<void> recordSyncClock(
  SyncMetaStore syncMeta, {
  required DateTime serverDate,
  required DateTime deviceNow,
  required MonotonicReading? reading,
}) async {
  final offsetMs = serverDate.difference(deviceNow).inMilliseconds;
  await syncMeta.setClockOffsetSeconds(offsetMs / 1000.0);
  if (reading == null) return;
  await syncMeta.setClockReference(
    SyncClockReference(
      serverDate: serverDate,
      elapsedRealtimeMs: reading.elapsedRealtimeMs,
      bootCount: reading.bootCount,
    ),
  );
}

/// Measures the clock offset at the moment a scan or completion is recorded,
/// for `ExecutionRepository` to queue with it (see [clockOffsetAtScan]).
///
///     final offset = await scanClockOffset.at(scannedAt);
class ScanClockOffset {
  const ScanClockOffset({required this._syncMeta, required this._clock});

  final SyncMetaStore _syncMeta;
  final MonotonicClock _clock;

  /// [deviceNow] is the device time the payload records (`scanned_at` /
  /// `completed_at`), taken just before this call. The boot-relative clock
  /// is read first, so the two instants stay milliseconds apart.
  Future<double?> at(DateTime deviceNow) async {
    final reading = await _clock.read();
    final SyncClockReference? reference;
    try {
      reference = await _syncMeta.getClockReference();
      // A garbled reference must not fail the scan's write (RNF06): it only
      // leaves the offset unknown.
    } on FormatException {
      return null;
    }
    return clockOffsetAtScan(
      reference: reference,
      reading: reading,
      deviceNow: deviceNow,
    );
  }
}
