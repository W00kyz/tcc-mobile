import 'dart:convert';

/// What the device knew at its last successful sync: the server's `Date`
/// ([serverDate]) and the boot-relative clock read right after it
/// ([elapsedRealtimeMs], [bootCount] — see `MonotonicReading`). From it, the
/// server time at any later instant of the same boot is
/// `serverDate + (elapsedNow - elapsedRealtimeMs)`, whatever the user did to
/// the wall clock meanwhile.
class SyncClockReference {
  const SyncClockReference({
    required this.serverDate,
    required this.elapsedRealtimeMs,
    required this.bootCount,
  });

  /// Throws [FormatException] naming the offending text when [raw] is not
  /// the JSON [toJsonText] writes.
  factory SyncClockReference.fromJsonText(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException(
        'Sync clock reference "$raw" is not a JSON object; expected '
        '{"server_date_ms": int, "elapsed_realtime_ms": int, '
        '"boot_count": int?}.',
      );
    }
    final serverMs = decoded['server_date_ms'];
    final elapsedMs = decoded['elapsed_realtime_ms'];
    final bootCount = decoded['boot_count'];
    if (serverMs is! int || elapsedMs is! int || bootCount is! int?) {
      throw FormatException(
        'Sync clock reference "$raw" has a missing or non-integer field; '
        'expected server_date_ms and elapsed_realtime_ms as int.',
      );
    }
    return SyncClockReference(
      serverDate: DateTime.fromMillisecondsSinceEpoch(serverMs, isUtc: true),
      elapsedRealtimeMs: elapsedMs,
      bootCount: bootCount,
    );
  }

  final DateTime serverDate;
  final int elapsedRealtimeMs;
  final int? bootCount;

  String toJsonText() => jsonEncode({
    'server_date_ms': serverDate.millisecondsSinceEpoch,
    'elapsed_realtime_ms': elapsedRealtimeMs,
    'boot_count': bootCount,
  });
}
