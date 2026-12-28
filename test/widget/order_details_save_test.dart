import 'package:allo_coursier_app/domain/delivery_schedule.dart';
import 'package:allo_coursier_app/models/user_model.dart';
import 'package:allo_coursier_app/screens/business_client/order_details_screen.dart';
import 'package:allo_coursier_app/services/commande_api_service.dart';
import 'package:allo_coursier_app/services/session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mock_api.dart';

void main() {
  testWidgets('saving a phone change keeps the existing ville without re-picking it',
      (tester) async {
    SessionController.instance.rememberUser(
      const UserModel(
        id: '203',
        email: 'exp@allo.tn',
        name: 'Expéditeur',
        role: 'business_client',
      ),
    );

    final delivery = firstSelectableDeliveryDate(weekdaysFor('Zaghouan'));
    final ymd =
        '${delivery.year}-${delivery.month.toString().padLeft(2, '0')}-${delivery.day.toString().padLeft(2, '0')}';
    Map<String, dynamic>? patched;

    final order = {
      'id': '88',
      'client_nom': 'Sami',
      'client_telephone': '22111333',
      'client_adresse': 'Rue 1',
      'client_ville': 'El Fahs',
      'client_gouvernorat': 'Zaghouan',
      'produit_nom': 'Huile',
      'status': 'En cours',
      'produit_prix_total': 38,
      'frais_livraison': 8,
      'expediteur_id': '203',
      'delivery_date': ymd,
    };

    final api = createMockApi((options) {
      if (options.method == 'PATCH') {
        patched = Map<String, dynamic>.from(options.data as Map);
        return Response(
          requestOptions: options,
          statusCode: 200,
          data: ok({...order, ...patched!}),
        );
      }
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok(order),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: OrderDetailsScreen(
          orderId: '88',
          commandeService: CommandeApiService(api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sami'), findsOneWidget);

    final detailsScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('تعديل الطلب'),
      240,
      scrollable: detailsScroll,
    );
    await tester.tap(find.text('تعديل الطلب'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.enterText(find.widgetWithText(TextField, 'الهاتف'), '98765432');
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('حفظ التعديلات'),
      300,
      scrollable: detailsScroll,
    );
    await tester.ensureVisible(find.text('حفظ التعديلات'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ التعديلات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(patched, isNotNull);
    expect(patched!['client_telephone'], '98765432');
    expect(patched!['client_ville'], 'El Fahs');
    expect(find.text('تم تحديث الطلب'), findsOneWidget);
  });
}
