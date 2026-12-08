import 'package:drift/drift.dart';
import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/local/pending_operation.dart';
import 'package:route_monitor/local/pending_operation_mapper.dart';

/// Every [PendingOpKind.impediment] row of [routeId], in any state — a
/// delivered (`synced`) one included: the stop it impeded stays impeded.
SimpleSelectStatement<$PendingOperationsTable, PendingOperation>
impedimentRowsOf(AppDatabase db, String routeId) =>
    db.select(db.pendingOperations)..where(
      (row) =>
          row.routeId.equals(routeId) &
          row.kind.equals(PendingOpKind.impediment.name),
    );

/// The `route_stop_id` of each `STOP`-scope impediment among [rows].
Set<String> impededStopIdsOf(Iterable<PendingOperation> rows) => {
  for (final row in rows.map(pendingOperationRowOf))
    if (row.payload['scope'] == 'STOP')
      if (row.payload['route_stop_id'] case final String stopId) stopId,
};

/// Whether [routeId] already has an impediment of [scope] for [routeStopId]
/// (null for `ROUTE_REMAINDER`), queued or delivered. The scope and stop live
/// inside the JSON payload, so they are matched here rather than in SQL; a
/// route holds a handful of impediments at most.
///
///     await hasImpedimentOf(db, 'r1', scope: 'STOP', routeStopId: 's1');
Future<bool> hasImpedimentOf(
  AppDatabase db,
  String routeId, {
  required String scope,
  required String? routeStopId,
}) async {
  final rows = await impedimentRowsOf(db, routeId).get();
  return rows
      .map(pendingOperationRowOf)
      .any(
        (row) =>
            row.payload['scope'] == scope &&
            row.payload['route_stop_id'] == routeStopId,
      );
}
