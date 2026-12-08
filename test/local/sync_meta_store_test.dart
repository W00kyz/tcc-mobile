import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/local/sync_meta_store.dart';

import '../support/in_memory_database.dart';

void main() {
  late DriftSyncMetaStore store;

  setUp(() {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    store = DriftSyncMetaStore(db);
  });

  test('getClockOffsetSeconds is null before it is ever set', () async {
    expect(await store.getClockOffsetSeconds(), isNull);
  });

  test(
    'setClockOffsetSeconds then getClockOffsetSeconds round-trips the double',
    () async {
      await store.setClockOffsetSeconds(-12.5);

      expect(await store.getClockOffsetSeconds(), -12.5);
    },
  );

  test('setClockOffsetSeconds overwrites a previous value', () async {
    await store.setClockOffsetSeconds(3.5);
    await store.setClockOffsetSeconds(0.25);

    expect(await store.getClockOffsetSeconds(), 0.25);
  });

  test('the app is not in the foreground before the flag is written', () async {
    expect(await store.getAppInForeground(), isFalse);
  });

  test('setAppInForeground round-trips both ways', () async {
    await store.setAppInForeground(inForeground: true);
    expect(await store.getAppInForeground(), isTrue);

    await store.setAppInForeground(inForeground: false);
    expect(await store.getAppInForeground(), isFalse);
  });

  test('getClockReference is null before any sync stored one', () async {
    expect(await store.getClockReference(), isNull);
  });

  test('setClockReference round-trips the server date, the boot clock and '
      'the boot count, and overwrites the previous one', () async {
    await store.setClockReference(
      SyncClockReference(
        serverDate: DateTime.utc(2026, 12, 8, 9),
        elapsedRealtimeMs: 1,
        bootCount: 1,
      ),
    );
    await store.setClockReference(
      SyncClockReference(
        serverDate: DateTime.utc(2026, 12, 8, 12, 0, 5),
        elapsedRealtimeMs: 98765432,
        bootCount: 42,
      ),
    );

    final reference = (await store.getClockReference())!;
    expect(reference.serverDate, DateTime.utc(2026, 12, 8, 12, 0, 5));
    expect(reference.serverDate.isUtc, isTrue);
    expect(reference.elapsedRealtimeMs, 98765432);
    expect(reference.bootCount, 42);
  });

  test('a reference without a boot count round-trips it as null', () async {
    await store.setClockReference(
      SyncClockReference(
        serverDate: DateTime.utc(2026, 12, 8),
        elapsedRealtimeMs: 7,
        bootCount: null,
      ),
    );

    expect((await store.getClockReference())!.bootCount, isNull);
  });

  test('SyncClockReference.fromJsonText names the bad text', () {
    expect(
      () => SyncClockReference.fromJsonText('[1]'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('"[1]"'),
        ),
      ),
    );
    expect(
      () => SyncClockReference.fromJsonText('{"server_date_ms": "x"}'),
      throwsA(isA<FormatException>()),
    );
  });
}
