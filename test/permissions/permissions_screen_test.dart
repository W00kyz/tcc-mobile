import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/monitoring/location_mode.dart';
import 'package:route_monitor/monitoring/monitoring_providers.dart';
import 'package:route_monitor/permissions/permission_providers.dart';
import 'package:route_monitor/permissions/permissions_screen.dart';
import 'package:route_monitor/ui/app_theme.dart';

import '../routing/map_home_fakes.dart';
import '../support/fake_onboarding_store.dart';

Future<ProviderContainer> _pumpScreen(
  WidgetTester tester,
  PermissionPort port, {
  RecordingOnboardingStore? store,
}) async {
  final container = ProviderContainer(
    overrides: [
      permissionPortProvider.overrideWithValue(port),
      onboardingStoreProvider.overrideWithValue(
        store ?? RecordingOnboardingStore(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: const PermissionsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Finder _switchFor(String label) =>
    find.widgetWithText(SwitchListTile, label, skipOffstage: false);

SwitchListTile _tile(WidgetTester tester, String label) =>
    tester.widget<SwitchListTile>(_switchFor(label));

FilledButton _continueButton(WidgetTester tester) =>
    tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, AppStrings.permissionsContinue),
    );

void main() {
  testWidgets('shows_one_switch_per_permission_reflecting_the_state', (
    tester,
  ) async {
    await _pumpScreen(tester, FakePermissions(cameraGranted: false));

    expect(find.byType(SwitchListTile, skipOffstage: false), findsNWidgets(4));
    expect(_tile(tester, AppStrings.permissionLocationLabel).value, isTrue);
    expect(_tile(tester, AppStrings.permissionCameraLabel).value, isFalse);
    expect(
      _tile(tester, AppStrings.permissionNotificationsLabel).value,
      isTrue,
    );
    expect(_tile(tester, AppStrings.permissionAlwaysLabel).value, isFalse);
    expect(find.text(AppStrings.permissionsTitle), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('a_granted_switch_looks_active_and_asks_nothing_when_tapped', (
    tester,
  ) async {
    final port = FakePermissions();
    await _pumpScreen(tester, port);

    // Not null: a null callback paints the switch dimmed, as "disabled".
    expect(
      _tile(tester, AppStrings.permissionCameraLabel).onChanged,
      isNotNull,
    );
    await tester.tap(_switchFor(AppStrings.permissionCameraLabel));
    await tester.pumpAndSettle();

    // It cannot be switched off from here, nor asked again.
    expect(_tile(tester, AppStrings.permissionCameraLabel).value, isTrue);
    expect(port.cameraRequests, 0);
  });

  testWidgets('continue_is_disabled_until_the_required_ones_are_granted', (
    tester,
  ) async {
    await _pumpScreen(tester, FakePermissions(cameraGranted: false));
    expect(_continueButton(tester).onPressed, isNull);

    await tester.tap(_switchFor(AppStrings.permissionCameraLabel));
    await tester.pumpAndSettle();

    expect(_tile(tester, AppStrings.permissionCameraLabel).value, isTrue);
    expect(_continueButton(tester).onPressed, isNotNull);
  });

  testWidgets('continue_enables_without_location_always', (tester) async {
    final store = RecordingOnboardingStore();
    final container = await _pumpScreen(
      tester,
      FakePermissions(),
      store: store,
    );
    expect(_tile(tester, AppStrings.permissionAlwaysLabel).value, isFalse);

    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.permissionsContinue),
    );
    await tester.pumpAndSettle();

    expect(store.markDoneCalls, greaterThanOrEqualTo(1));
    expect(container.read(onboardingPendingProvider), isFalse);
  });

  testWidgets(
    'refused_required_permission_keeps_continue_disabled_and_offers_settings',
    (tester) async {
      final port = FakePermissions(cameraGranted: false, grantsCamera: false);
      await _pumpScreen(tester, port);
      // Before any attempt the OS dialog is still the way: no settings yet.
      expect(find.text(AppStrings.permissionsOpenSettings), findsNothing);

      await tester.tap(_switchFor(AppStrings.permissionCameraLabel));
      await tester.pumpAndSettle();

      expect(_tile(tester, AppStrings.permissionCameraLabel).value, isFalse);
      expect(_continueButton(tester).onPressed, isNull);
      expect(find.text(AppStrings.permissionsSettingsHint), findsOneWidget);
      await tester.tap(find.text(AppStrings.permissionsOpenSettings));
      await tester.pumpAndSettle();
      expect(port.settingsOpened, 1);
    },
  );

  testWidgets('location_always_switch_waits_for_location', (tester) async {
    final port = FakePermissions(whileInUseGranted: false);
    final container = await _pumpScreen(tester, port);
    expect(_tile(tester, AppStrings.permissionAlwaysLabel).onChanged, isNull);

    port.whileInUseGranted = true;
    await container.read(permissionStatesProvider.notifier).refresh();
    await tester.pumpAndSettle();

    expect(
      _tile(tester, AppStrings.permissionAlwaysLabel).onChanged,
      isNotNull,
    );
  });

  testWidgets('a_request_failing_on_the_platform_keeps_the_switch_off', (
    tester,
  ) async {
    await _pumpScreen(tester, ThrowingPermissions());

    await tester.tap(_switchFor(AppStrings.permissionLocationLabel));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_tile(tester, AppStrings.permissionLocationLabel).value, isFalse);
    expect(_continueButton(tester).onPressed, isNull);
  });
}
