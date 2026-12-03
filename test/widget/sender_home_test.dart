import 'package:allo_coursier_app/screens/business_client/dashboard_screen.dart';
import 'package:allo_coursier_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sender hero shows counts the sender cares about', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: SenderHeroCard(
            dateLabel: 'jeudi 22 octobre',
            greeting: 'Bonjour, verona',
            total: 12,
            circulation: 4,
            delivered: 6,
            deliveredPct: '50.0 %',
            paid: 3,
            paidPct: '25.0 %',
          ),
        ),
      ),
    );

    expect(find.text('Bonjour, verona'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('50.0 %'), findsOneWidget);
    expect(find.text('25.0 %'), findsOneWidget);
    expect(find.text('طرداً إجمالاً'), findsOneWidget);
  });
}
