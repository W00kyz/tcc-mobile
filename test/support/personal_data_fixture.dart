import 'package:route_monitor/privacy/my_data_api.dart';

/// A "Meus dados" aggregate for tests: Ana da Silva, of Limpa Tudo, unless a
/// test passes its own [fieldWorker] (or null, an account with no record).
///
///     personalDataWith(fieldWorker: null)
PersonalData personalDataWith({
  FieldWorkerInfo? fieldWorker = const FieldWorkerInfo(
    id: 'fw-1',
    fullName: 'Ana da Silva',
    contractorCompanyId: 'co-9',
    contractorCompanyName: 'Limpa Tudo',
    serviceTypeIds: ['st-1'],
  ),
  List<ConsentEntry> consent = const [],
  List<AuthEvent> authEvents = const [],
}) => PersonalData(
  profile: Profile(
    id: 'u-1',
    email: 'ana@example.com',
    name: 'Ana Field',
    role: 'FIELD_WORKER',
    isActive: true,
    createdAt: DateTime.utc(2026, 1, 2),
  ),
  fieldWorker: fieldWorker,
  consentHistory: consent,
  authEvents: authEvents,
  executionsSummary: TimeSpan(
    total: 12,
    firstAt: DateTime.utc(2026, 1, 5),
    lastAt: DateTime.utc(2026, 3, 20),
  ),
  evidenceSummary: const EvidenceSummary(totalItems: 40, totalBytes: 2048),
  positionsSummary: const TimeSpan(total: 0, firstAt: null, lastAt: null),
  notificationsSummary: const NotificationsSummary(total: 7, unread: 2),
);
