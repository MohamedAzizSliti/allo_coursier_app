import 'package:allo_coursier_app/models/user_model.dart';
import 'package:allo_coursier_app/screens/business_client/orders_screen.dart';
import 'package:allo_coursier_app/services/commande_api_service.dart';
import 'package:allo_coursier_app/services/session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mock_api.dart';

void main() {
  Map<String, dynamic> order({
    required String id,
    required String status,
    required String client,
    double total = 10,
  }) =>
      {
        'id': id,
        'client_nom': client,
        'status': status,
        'produit_prix_total': total,
        'expediteur_id': '203',
      };

  testWidgets('selecting En cours reloads that shipment and hides other statuses',
      (tester) async {
    SessionController.instance.rememberUser(
      const UserModel(
        id: '203',
        email: 'exp@allo.tn',
        name: 'Expéditeur',
        role: 'business_client',
      ),
    );

    final shipments = <String?>[];
    final api = createMockApi((options) {
      expect(options.path, '/users/203/colis');
      final shipment = options.queryParameters['shipment'] as String?;
      shipments.add(shipment);
      if (shipment == 'En cours') {
        return Response(
          requestOptions: options,
          statusCode: 200,
          data: ok({
            'rows': [order(id: '1', status: 'En cours', client: 'Sami')],
            'total': 1,
            'sum': 10,
          }),
        );
      }
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok({
          'rows': [
            order(id: '1', status: 'En cours', client: 'Sami', total: 10),
            order(id: '2', status: 'Annuler', client: 'Nour', total: 20),
            order(id: '3', status: 'En dépôt', client: 'Lina', total: 30),
          ],
          'total': 3,
          'sum': 60,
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

    expect(find.textContaining('Sami'), findsOneWidget);
    expect(find.textContaining('Nour'), findsOneWidget);
    expect(find.textContaining('Lina'), findsOneWidget);
    expect(find.textContaining('3'), findsWidgets);

    await tester.tap(find.widgetWithText(FilterChip, 'جارٍ'));
    await tester.pumpAndSettle();

    expect(shipments, contains('En cours'));
    expect(find.textContaining('Sami'), findsOneWidget);
    expect(find.textContaining('Nour'), findsNothing);
    expect(find.textContaining('Lina'), findsNothing);
    expect(find.textContaining('1 طلب'), findsOneWidget);
  });
}
