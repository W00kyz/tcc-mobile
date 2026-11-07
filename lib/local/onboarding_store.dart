import 'package:route_monitor/local/app_database.dart';
import 'package:route_monitor/permissions/onboarding_store.dart';

/// [OnboardingStore] as one row of the flat `SyncMeta` key/value table — a
/// device flag, so it outlives a restart.
class DriftOnboardingStore implements OnboardingStore {
  DriftOnboardingStore(this._db);

  final AppDatabase _db;

  static const _key = 'permissions_onboarding_done';

  @override
  Future<bool> isDone() async {
    final row = await (_db.select(
      _db.syncMeta,
    )..where((row) => row.key.equals(_key))).getSingleOrNull();
    return row != null;
  }

  @override
  Future<void> markDone() {
    return _db
        .into(_db.syncMeta)
        .insertOnConflictUpdate(
          SyncMetaCompanion.insert(key: _key, value: 'true'),
        );
  }
}
