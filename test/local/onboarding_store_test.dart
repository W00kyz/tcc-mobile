import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/local/onboarding_store.dart';

import '../support/in_memory_database.dart';

void main() {
  test('onboarding_store_remembers_done_across_instances', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);

    expect(await DriftOnboardingStore(db).isDone(), isFalse);
    await DriftOnboardingStore(db).markDone();

    expect(await DriftOnboardingStore(db).isDone(), isTrue);
  });
}
