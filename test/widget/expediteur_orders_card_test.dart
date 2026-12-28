import 'package:allo_coursier_app/models/user_model.dart';
import 'package:allo_coursier_app/screens/business_client/orders_screen.dart';
import 'package:allo_coursier_app/services/commande_api_service.dart';
import 'package:allo_coursier_app/services/session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mock_api.dart';

void main() {
  testWidgets('mes colis card shows product, client, ville, phone and amount',
      (tester) async {
    SessionController.instance.rememberUser(
      const UserModel(
        id: '203',
        email: 'exp@allo.tn',
        name: 'Expéditeur',
        role: 'business_client',
      ),
    );

    final api = createMockApi((options) {
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok({
          'rows': [
            {
              'id': '88',
              'client_nom': 'Sami',
              'client_telephone': '22111333 / 98765432',
              'client_ville': 'El Fahs',
              'produit_nom': 'Huile',
              'status': 'En cours',
              'produit_prix_total': 38,
              'expediteur_id': '203',
              'delivery_date': '2026-12-30',
            },
          ],
          'total': 1,
          'sum': 38,
        }),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: OrdersScreen(
          commandeService: CommandeApiService(api),
          userId: '203',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('HT88'), findsOneWidget);
    expect(find.textContaining('Huile'), findsOneWidget);
    expect(find.textContaining('Sami'), findsOneWidget);
    expect(find.textContaining('El Fahs'), findsOneWidget);
    expect(find.textContaining('22111333'), findsOneWidget);
    expect(find.textContaining('98765432'), findsOneWidget);
    final card = find.byKey(const Key('order-card-88'));
    expect(card, findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('38')), findsWidgets);
    expect(find.descendant(of: card, matching: find.textContaining('جارٍ')), findsOneWidget);
  });
}
