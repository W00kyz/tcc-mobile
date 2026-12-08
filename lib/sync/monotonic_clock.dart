import 'package:flutter/services.dart';

/// One read of the device's boot-relative clock: [elapsedRealtimeMs] is
/// Android's `SystemClock.elapsedRealtime()` (milliseconds since boot, deep
/// sleep included), which the user cannot move by changing the date or time.
/// [bootCount] is `Settings.Global.BOOT_COUNT`, null when the device does not
/// expose it; two reads compare only within the same boot.
class MonotonicReading {
  const MonotonicReading({
    required this.elapsedRealtimeMs,
    required this.bootCount,
  });

  final int elapsedRealtimeMs;
  final int? bootCount;
}

/// The seam over the platform clock that ignores wall-clock edits, so the
/// app can measure the time really elapsed since its last sync (the clock
/// offset at scan time, `ScanClockOffset`). Tests inject a fake.
///
///     final reading = await clock.read(); // null when unavailable
// A class, not a function type: the fake and the platform version are named,
// injectable implementations (project rule: wrap the vendor API).
// ignore: one_member_abstracts
abstract class MonotonicClock {
  /// Null when the platform cannot answer (no channel on this engine, e.g.
  /// the background drain's, or a platform error): the caller then has no
  /// trustworthy elapsed time and must not guess one.
  Future<MonotonicReading?> read();
}

/// [MonotonicClock] over the `MethodChannel` `MainActivity` registers.
class PlatformMonotonicClock implements MonotonicClock {
  const PlatformMonotonicClock({
    this._channel = const MethodChannel(channelName),
  });

  /// DO NOT CHANGE: must match `MONOTONIC_CLOCK_CHANNEL` in `MainActivity.kt`.
  static const channelName = 'br.edu.ufcg.pu.route_monitor/monotonic_clock';

  final MethodChannel _channel;

  @override
  Future<MonotonicReading?> read() async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('read');
      return raw == null ? null : _parse(raw);
      // Deliberately broad: a missing handler (the headless background engine
      // registers no channel), a platform failure or an uninitialized binding
      // all mean "no reading" — never a failed scan or a failed sync.
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }

  MonotonicReading? _parse(Map<String, Object?> raw) {
    final elapsed = raw['elapsedRealtimeMs'];
    if (elapsed is! int) return null;
    final bootCount = raw['bootCount'];
    return MonotonicReading(
      elapsedRealtimeMs: elapsed,
      bootCount: bootCount is int ? bootCount : null,
    );
  }
}
