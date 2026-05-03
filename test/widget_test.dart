// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:crash_game/main.dart';

void main() {
  testWidgets('crash game smoke test', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    await tester.pumpWidget(const CrashGameApp());

    expect(find.text('HashRise Crash'), findsOneWidget);
    expect(find.text('SHA-256 provably fair'), findsOneWidget);
    expect(find.text('Fairness Check'), findsOneWidget);
    expect(find.textContaining('Bet'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'Bet \$25.00'));
    await tester.pump();

    expect(
      find.widgetWithText(FilledButton, 'Cash Out \$25.00'),
      findsOneWidget,
    );
    await tester.binding.setSurfaceSize(null);
  });
}
