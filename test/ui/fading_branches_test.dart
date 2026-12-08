import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:route_monitor/ui/fading_branches.dart';

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => taps++),
    child: Text('taps $taps'),
  );
}

Widget _host(int index, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: FadingBranches(
      currentIndex: index,
      children: const [_Counter(), Text('second')],
    ),
  ),
);

void main() {
  testWidgets('only the active branch is on screen once the fade ends', (
    tester,
  ) async {
    await tester.pumpWidget(_host(0));
    expect(find.text('taps 0'), findsOneWidget);
    expect(find.text('second'), findsNothing);

    await tester.pumpWidget(_host(1));
    await tester.pumpAndSettle();

    expect(find.text('second'), findsOneWidget);
    expect(find.text('taps 0'), findsNothing);
  });

  testWidgets('a branch left behind keeps its state', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.tap(find.text('taps 0'));
    await tester.pump();

    await tester.pumpWidget(_host(1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();

    expect(find.text('taps 1'), findsOneWidget);
  });

  testWidgets('both branches show while the swap is in flight', (tester) async {
    await tester.pumpWidget(_host(0));

    await tester.pumpWidget(_host(1));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('second'), findsOneWidget);
    expect(find.text('taps 0'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion swaps at once', (tester) async {
    await tester.pumpWidget(_host(0, reduce: true));

    await tester.pumpWidget(_host(1, reduce: true));
    await tester.pump();

    expect(find.text('second'), findsOneWidget);
    expect(find.text('taps 0'), findsNothing);
  });
}
