// Widget tests for the BudgetRing custom component: its colour rule
// (teal -> amber at 75 % -> red at 100 %), its animation and its
// screen-reader label.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roamly/shared/widgets/budget_ring.dart';

void main() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0E7C86));

  test('colour: primary below 75 %, amber from 75 %, error from 100 %', () {
    expect(BudgetRing.colorFor(scheme, 0), scheme.primary);
    expect(BudgetRing.colorFor(scheme, 0.74), scheme.primary);
    expect(BudgetRing.colorFor(scheme, 0.75), Colors.amber.shade700);
    expect(BudgetRing.colorFor(scheme, 0.99), Colors.amber.shade700);
    expect(BudgetRing.colorFor(scheme, 1.0), scheme.error);
    expect(BudgetRing.colorFor(scheme, 1.4), scheme.error);
  });

  testWidgets('animates up to the value and has a readable label', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: BudgetRing(fraction: 0.8, child: Text('80%'))),
        ),
      ),
    );

    // The ring animates from 0 to 0.8.
    final animation = tester.widget<TweenAnimationBuilder<double>>(
      find.byType(TweenAnimationBuilder<double>),
    );
    expect(animation.tween.begin, 0);
    expect(animation.tween.end, 0.8);

    await tester.pumpAndSettle(); // let the animation finish
    expect(find.text('80%'), findsOneWidget);
    expect(
      find.bySemanticsLabel('80 percent of the budget spent'),
      findsOneWidget,
    );
  });

  testWidgets('over budget: the label says more than 100 percent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BudgetRing(fraction: 1.25))),
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('125 percent of the budget spent'),
      findsOneWidget,
    );
  });
}
