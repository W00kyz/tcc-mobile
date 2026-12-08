import 'dart:convert';

import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/local/sync_clock_reference.dart';

export 'package:route_monitor/local/sync_clock_reference.dart';

/// Flat key/value bookkeeping for the sync worker (spec Ruling 9). Values are
/// stored as text in the `SyncMeta.value` column; each accessor owns its own
/// key and its own text<->value coding.
abstract class SyncMetaStore {
  /// The device-vs-server clock skew in seconds (server minus device), or
  /// null before the worker has ever measured it.
  Future<double?> getClockOffsetSeconds();

  Future<void> setClockOffsetSeconds(double seconds);

  /// The server time and boot-relative clock at the last successful sync,
  /// or null before the first one — what `ScanClockOffset` measures a scan's
  /// clock offset against.
  Future<SyncClockReference?> getClockReference();

  Future<void> setClockReference(SyncClockReference reference);

  /// Whether the app was last seen in the foreground — written by
  /// `SyncTriggers` on each lifecycle change, read by the background drain,
  /// which posts no OS notification while it is true (redesign §6.9: the
  /// snackbars cover it). False before it was ever written.
  Future<bool> getAppInForeground();

  Future<void> setAppInForeground({required bool inForeground});

  /// The ids of the rejected location completions the worker was already told
  /// about (`RefusalNotices`): the background drain rejects them on another
  /// isolate, so "already told" has to live in the file the isolates share.
  Future<Set<String>> getAcknowledgedRefusals();

  Future<void> setAcknowledgedRefusals(Set<String> operationIds);
}

class DriftSyncMetaStore implements SyncMetaStore {
  DriftSyncMetaStore(this._db);

  final AppDatabase _db;

  static const _clockOffsetKey = 'clock_offset_seconds';

  /// JSON, see [SyncClockReference.toJsonText]. A key in the existing table:
  /// no schema change, so no migration.
  static const _clockReferenceKey = 'clock_reference';

  /// `'1'` / `'0'`. A row in SQLite rather than memory: the background drain
  /// runs on another isolate (or another engine) and shares only the file.
  static const _appInForegroundKey = 'app_in_foreground';

  /// A JSON list of operation ids.
  static const _acknowledgedRefusalsKey = 'acknowledged_refusals';

  @override
  Future<double?> getClockOffsetSeconds() async {
    final raw = await _get(_clockOffsetKey);
    return raw == null ? null : double.parse(raw);
  }

  @override
  Future<void> setClockOffsetSeconds(double seconds) =>
      _set(_clockOffsetKey, seconds.toString());

  @override
  Future<SyncClockReference?> getClockReference() async {
    final raw = await _get(_clockReferenceKey);
    return raw == null ? null : SyncClockReference.fromJsonText(raw);
  }

  @override
  Future<void> setClockReference(SyncClockReference reference) =>
      _set(_clockReferenceKey, reference.toJsonText());

  @override
  Future<bool> getAppInForeground() async =>
      await _get(_appInForegroundKey) == '1';

  @override
  Future<void> setAppInForeground({required bool inForeground}) =>
      _set(_appInForegroundKey, inForeground ? '1' : '0');

  @override
  Future<Set<String>> getAcknowledgedRefusals() async {
    final raw = await _get(_acknowledgedRefusalsKey);
    if (raw == null) return {};
    return {for (final id in jsonDecode(raw) as List<dynamic>) id as String};
  }

  @override
  Future<void> setAcknowledgedRefusals(Set<String> operationIds) =>
      _set(_acknowledgedRefusalsKey, jsonEncode(operationIds.toList()));

  Future<String?> _get(String key) async {
    final row = await (_db.select(
      _db.syncMeta,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _set(String key, String value) {
    return _db
        .into(_db.syncMeta)
        .insertOnConflictUpdate(
          SyncMetaCompanion.insert(key: key, value: value),
        );
  }
}
