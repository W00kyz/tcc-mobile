import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:route_monitor/auth/auth_providers.dart';
import 'package:route_monitor/privacy/my_data_api.dart';

final myDataApiProvider = Provider<MyDataApi>((ref) {
  final dio = buildSessionDio(ref);
  return DioMyDataApi(dio);
});

/// The aggregate behind the "Meus dados" transparency screen (LGPD, RNF10).
final myDataProvider = FutureProvider<PersonalData>(
  (ref) => ref.watch(myDataApiProvider).fetch(),
);

/// Who the signed-in worker is, as the home's top bar shows it before there
/// is a route to read the name from: the `name` and the contractor `company`.
typedef WorkerIdentity = ({String name, String company});

/// The worker's identity, or null while [myDataProvider] loads, fails (the
/// top bar then stays as it is offline) or the account is not linked to a
/// field-worker record.
///
///     final identity = ref.watch(workerIdentityProvider);
///     final title = identity?.name;
final workerIdentityProvider = Provider<WorkerIdentity?>((ref) {
  final worker = ref.watch(myDataProvider).asData?.value.fieldWorker;
  if (worker == null) return null;
  return (name: worker.fullName, company: worker.contractorCompanyName);
});
