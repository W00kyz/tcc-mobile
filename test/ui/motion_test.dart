import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/ui/motion.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

double _opacityOf(WidgetTester tester) =>
    tester.widget<Opacity>(find.byType(Opacity)).opacity;

void main() {
  group('EnterTransition', () {
    testWidgets('starts invisible and settles fully visible', (tester) async {
      await tester.pumpWidget(_host(const EnterTransition(child: Text('hi'))));

      expect(_opacityOf(tester), 0);
      await tester.pumpAndSettle();

      expect(_opacityOf(tester), 1);
    });

    testWidgets('a later row waits behind the first', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              EnterTransition(child: Text('first')),
              EnterTransition(index: 4, child: Text('fifth')),
            ],
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 120));

      final opacities = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .map((o) => o.opacity)
          .toList();
      expect(opacities.first, greaterThan(0));
      expect(opacities.last, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('reduced motion shows it at once', (tester) async {
      await tester.pumpWidget(
        _host(const EnterTransition(child: Text('hi')), reduce: true),
      );

      expect(_opacityOf(tester), 1);
    });
  });

  group('motionDuration', () {
    testWidgets('is zero under reduced motion, the given one otherwise', (
      tester,
    ) async {
      late Duration normal;
      late Duration reduced;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              normal = motionDuration(context, kMotionMedium);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              reduced = motionDuration(context, kMotionMedium);
              return const SizedBox.shrink();
            },
          ),
          reduce: true,
        ),
      );

      expect(normal, kMotionMedium);
      expect(reduced, Duration.zero);
    });
  });

  testWidgets('FillCrossfade swaps its child and settles', (tester) async {
    Widget host(String key) => _host(
      FillCrossfade(
        child: SizedBox.expand(key: ValueKey(key), child: Text(key)),
      ),
    );
    await tester.pumpWidget(host('a'));
    await tester.pumpWidget(host('b'));
    await tester.pumpAndSettle();

    expect(find.text('a'), findsNothing);
    expect(find.text('b'), findsOneWidget);
  });
}
