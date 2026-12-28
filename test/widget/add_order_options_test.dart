import 'package:allo_coursier_app/screens/business_client/add_order_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('add colis shows web options and an optional second client number',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AddOrderScreen()));
    await tester.pump();

    expect(find.text('قابل للكسر'), findsOneWidget);
    expect(find.text('يمكن الفتح قبل الدفع'), findsOneWidget);
    expect(find.text('طرد مجاني للزبون'), findsOneWidget);
    expect(find.text('الزبون يدفع رسوم التوصيل فقط'), findsOneWidget);
    final formScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('رقم ثاني (اختياري)'),
      240,
      scrollable: formScroll,
    );
    expect(find.text('رقم ثاني (اختياري)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('طرد مجاني للزبون'),
      -240,
      scrollable: formScroll,
    );

    await tester.enterText(find.widgetWithText(TextFormField, 'اسم المنتج').last, 'Huile');
    await tester.enterText(find.widgetWithText(TextFormField, 'الكمية (كغ)').first, '2');
    await tester.enterText(find.widgetWithText(TextFormField, 'السعر/كغ').first, '15');
    await tester.pump();

    expect(find.text('30.00 د.ت'), findsWidgets);

    await tester.tap(find.widgetWithText(SwitchListTile, 'الزبون يدفع رسوم التوصيل فقط'));
    await tester.pump();
    expect(find.text('0.00 د.ت'), findsWidgets);

    await tester.tap(find.widgetWithText(SwitchListTile, 'طرد مجاني للزبون'));
    await tester.pump();
    expect(find.text('0.00 د.ت'), findsWidgets);
    expect(find.text('30.00 د.ت'), findsWidgets);
  });
}
