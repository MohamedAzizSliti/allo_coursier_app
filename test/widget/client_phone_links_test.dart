import 'package:allo_coursier_app/widgets/client_phone_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows each stored client number as its own call target', (tester) async {
    final called = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClientPhoneLinks(
            phones: '22111333 / 98765432',
            onCall: called.add,
          ),
        ),
      ),
    );

    expect(find.text('22111333'), findsOneWidget);
    expect(find.text('98765432'), findsOneWidget);
    await tester.tap(find.text('98765432'));
    expect(called, ['98765432']);
  });
}
