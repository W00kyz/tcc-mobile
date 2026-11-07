import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/appeals/appeal_providers.dart';
import 'package:route_monitor/appeals/appeals_screen.dart';
import 'package:route_monitor/auth/auth_providers.dart';
import 'package:route_monitor/auth/auth_repository.dart';
import 'package:route_monitor/execution/execution_providers.dart';
import 'package:route_monitor/gamification/profile_screen.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/main.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permissions_screen.dart';

import 'appeals/fake_appeal_api.dart';
import 'routing/map_home_fakes.dart';
import 'support/fake_day_log_store.dart';

Session _worker(WorkerStanding standing, {bool consentRequired = false}) =>
    Session(
      accessToken: 'a',
      refreshToken: 'r',
      role: 'FIELD_WORKER',
      consentRequired: consentRequired,
      workerStanding: standing,
    );

const _pending = WorkerStanding(
  status: WorkerStatus.pendingApproval,
  active: true,
);
const _rejected = WorkerStanding(status: WorkerStatus.rejected, active: true);
const _approved = WorkerStanding(status: WorkerStatus.approved, active: true);
const _deactivated = WorkerStanding(
  status: WorkerStatus.approved,
  active: false,
);

/// [OnboardingPending] settled by the test instead of the device flag and
/// the OS, so building the real router touches no database or plugin.
class _ControlledOnboarding extends OnboardingPending {
  _ControlledOnboarding({this.initial = false});

  final bool initial;

  @override
  bool build() => initial;

  // A test double: the call reads as the load it simulates.
  // ignore: use_setters_to_change_properties, avoid_positional_boolean_parameters
  void set(bool pending) => state = pending;
}

void main() {
  group('signed out', () {
    test('only the login and sign-up screens are reachable', () {
      expect(appRedirect(null, '/entrar'), isNull);
      expect(appRedirect(null, '/cadastro'), isNull);
      expect(appRedirect(null, '/rota'), '/entrar');
      expect(appRedirect(null, '/aguardando-aprovacao'), '/entrar');
    });
  });

  group('approval gate', () {
    test('a pending worker waits for approval wherever they go', () {
      expect(appRedirect(_worker(_pending), '/rota'), '/aguardando-aprovacao');
      expect(
        appRedirect(_worker(_pending), '/meus-dados'),
        '/aguardando-aprovacao',
      );
      expect(appRedirect(_worker(_pending), '/aguardando-aprovacao'), isNull);
    });

    test('a rejected or deactivated worker lands on the same screen', () {
      expect(appRedirect(_worker(_rejected), '/rota'), '/aguardando-aprovacao');
      expect(
        appRedirect(_worker(_deactivated), '/rota'),
        '/aguardando-aprovacao',
      );
    });

    test('the gate comes before the consent screen', () {
      expect(
        appRedirect(_worker(_pending, consentRequired: true), '/rota'),
        '/aguardando-aprovacao',
      );
    });

    test('an approved, active worker moves on to the route', () {
      expect(appRedirect(_worker(_approved), '/aguardando-aprovacao'), '/rota');
      expect(appRedirect(_worker(_approved), '/cadastro'), '/rota');
      expect(appRedirect(_worker(_approved), '/rota'), isNull);
      expect(
        appRedirect(_worker(_approved, consentRequired: true), '/rota'),
        '/consentimento',
      );
    });

    test('a session without a standing is not held back', () {
      // Stored before the backend sent a status; a 403 refreshes it.
      expect(appRedirect(_worker(const WorkerStanding()), '/rota'), isNull);
    });
  });

  testWidgets('the app router shows the waiting screen to a pending worker', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWithBuild((ref, notifier) => _worker(_pending)),
        onboardingPendingProvider.overrideWith(_ControlledOnboarding.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(routerProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.approvalPendingMessage), findsOneWidget);
  });

  testWidgets('"/contestacoes" opens the appeals of an approved worker', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWithBuild(
          (ref, notifier) => _worker(_approved),
        ),
        appealApiProvider.overrideWithValue(RecordingAppealApi()),
        onboardingPendingProvider.overrideWith(_ControlledOnboarding.new),
      ],
    );
    addTearDown(container.dispose);
    // Straight there: the route screen on the way would reach the network.
    final router = container.read(routerProvider)..go('/contestacoes');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppealsScreen), findsOneWidget);
    // The root of its tab: nothing to go back to.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      appRedirect(_worker(_pending), '/contestacoes'),
      '/aguardando-aprovacao',
    );
  });

  testWidgets('"/perfil" opens the profile of an approved worker', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        sessionProvider.overrideWithBuild(
          (ref, notifier) => _worker(_approved),
        ),
        dayLogStoreProvider.overrideWithValue(RecordingDayLogStore()),
        onboardingPendingProvider.overrideWith(_ControlledOnboarding.new),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(routerProvider)..go('/perfil');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(appRedirect(_worker(_pending), '/perfil'), '/aguardando-aprovacao');
  });

  group('permissions onboarding gate', () {
    test('onboarding_comes_after_the_consent_gate', () {
      expect(
        appRedirect(_worker(_pending), '/rota', onboardingPending: true),
        '/aguardando-aprovacao',
      );
      expect(
        appRedirect(
          _worker(_approved, consentRequired: true),
          '/rota',
          onboardingPending: true,
        ),
        '/consentimento',
      );
      expect(
        appRedirect(null, '/permissoes', onboardingPending: true),
        '/entrar',
      );
    });

    test('permissoes_is_left_for_rota_when_onboarding_is_done', () {
      // The default (false) is what the router passes once it settles.
      expect(appRedirect(_worker(_approved), '/permissoes'), '/rota');
      expect(appRedirect(_worker(_approved), '/rota'), isNull);
    });

    testWidgets(
      'a_signed_in_worker_with_onboarding_pending_is_sent_to_permissoes',
      (
        tester,
      ) async {
        expect(
          appRedirect(_worker(_approved), '/rota', onboardingPending: true),
          '/permissoes',
        );
        expect(
          appRedirect(
            _worker(_approved),
            '/contestacoes',
            onboardingPending: true,
          ),
          '/permissoes',
        );
        expect(
          appRedirect(
            _worker(_approved),
            '/permissoes',
            onboardingPending: true,
          ),
          isNull,
        );

        // Through the real router: the load settling to "pending" after start
        // re-runs the redirect.
        final onboarding = _ControlledOnboarding();
        final container = ProviderContainer(
          overrides: [
            sessionProvider.overrideWithBuild(
              (ref, notifier) => _worker(_approved),
            ),
            appealApiProvider.overrideWithValue(RecordingAppealApi()),
            permissionPortProvider.overrideWithValue(
              FakePermissions(cameraGranted: false),
            ),
            onboardingPendingProvider.overrideWith(() => onboarding),
          ],
        );
        addTearDown(container.dispose);
        final router = container.read(routerProvider)..go('/contestacoes');
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppealsScreen), findsOneWidget);

        onboarding.set(true);
        await tester.pumpAndSettle();

        expect(find.byType(PermissionsScreen), findsOneWidget);
        // Outside the shell: no bottom bar to walk away through.
        expect(find.byType(NavigationBar), findsNothing);
        router.go('/contestacoes');
        await tester.pumpAndSettle();
        expect(find.byType(PermissionsScreen), findsOneWidget);
      },
    );
  });
}
