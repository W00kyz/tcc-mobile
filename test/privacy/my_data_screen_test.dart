import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/l10n/strings.dart';
import 'package:route_monitor/privacy/my_data_api.dart';
import 'package:route_monitor/privacy/my_data_providers.dart';
import 'package:route_monitor/privacy/my_data_screen.dart';

import '../support/personal_data_fixture.dart';

Future<void> _pump(
  WidgetTester tester,
  Future<PersonalData> Function(Ref ref) create, {
  bool settle = true,
}) async {
  // A tall viewport so the whole ListView is laid out at once — the render
  // assertions below check every section without scrolling.
  tester.view.physicalSize = const Size(1000, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [myDataProvider.overrideWith(create)],
      child: const MaterialApp(home: MyDataScreen()),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders every section with values from the provider', (
    tester,
  ) async {
    await _pump(
      tester,
      (ref) async => personalDataWith(
        consent: [
          ConsentEntry(noticeVersion: 3, acceptedAt: DateTime.utc(2026, 3, 20)),
        ],
        authEvents: [
          AuthEvent(
            event: 'LOGIN',
            ipAddress: '10.0.0.1',
            createdAt: DateTime.utc(2026, 3, 2),
          ),
        ],
      ),
    );

    expect(find.text(AppStrings.myDataSectionProfile), findsOneWidget);
    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text(AppStrings.myDataSectionFieldWorker), findsOneWidget);
    expect(find.text('Ana da Silva'), findsOneWidget);
    // The company reads by name, not by the id the server also sends.
    expect(find.text('Limpa Tudo'), findsOneWidget);
    expect(find.text('co-9'), findsNothing);
    expect(find.text(AppStrings.myDataSectionConsent), findsOneWidget);
    expect(find.text(AppStrings.myDataConsentVersion(3)), findsOneWidget);
    expect(find.text(AppStrings.myDataSectionAuthEvents), findsOneWidget);
    expect(find.text('LOGIN'), findsOneWidget);
    expect(find.text(AppStrings.myDataSectionExecutions), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text(AppStrings.myDataSectionNotifications), findsOneWidget);
  });

  testWidgets('shows a spinner while loading', (tester) async {
    await _pump(
      tester,
      (ref) => Completer<PersonalData>().future,
      settle: false,
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows the error string on failure', (tester) async {
    await _pump(
      tester,
      (ref) => Future.error(Exception('boom')),
    );

    expect(find.text(AppStrings.myDataError), findsOneWidget);
  });

  testWidgets('null field_worker and empty lists show the empty string', (
    tester,
  ) async {
    await _pump(
      tester,
      (ref) async => personalDataWith(fieldWorker: null),
    );

    expect(find.text(AppStrings.myDataEmpty), findsWidgets);

    final texts = tester.widgetList<Text>(find.byType(Text));
    for (final text in texts) {
      final value = text.data ?? '';
      expect(value.contains('Instance of'), isFalse);
      expect(value, isNot('null'));
    }
  });
}
