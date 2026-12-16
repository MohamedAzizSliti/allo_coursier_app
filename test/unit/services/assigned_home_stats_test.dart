import 'package:allo_coursier_app/models/user_model.dart';
import 'package:allo_coursier_app/services/commande_api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/mock_api.dart';

void main() {
  const driver = UserModel(
    id: '824',
    email: 'livreur@allocoursier.tn',
    name: 'Livreur',
    role: 'delivery_person',
    vehicleId: '29',
  );

  test('assignedHomeStats uses page totals and Livré rows for earnings', () async {
    final api = createMockApi((options) {
      final q = options.queryParameters;
      final shipment = q['shipment']?.toString() ?? '';
      final pageSize = int.tryParse('${q['pageSize']}') ?? 25;
      if (pageSize == 1) {
        final totals = {
          'En route': 3,
          'Relivrer': 1,
          'Retour': 0,
          'En dépôt': 2,
          'Livré': 2,
          'Annuler': 1,
        };
        return Response(
          requestOptions: options,
          statusCode: 200,
          data: ok({'rows': <dynamic>[], 'total': totals[shipment] ?? 0}),
        );
      }
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok({
          'rows': [
            {
              'id': '1',
              'status': 'Livrer',
              'vehicle_id': '29',
              'produit_prix_total': 30,
              'frais_livraison': 8,
            },
            {
              'id': '2',
              'status': 'Livrer',
              'vehicle_id': '29',
              'produit_prix_total': 20,
              'frais_livraison': 7,
            },
          ],
          'total': 2,
        }),
      );
    });

    final stats = await CommandeApiService(api).assignedHomeStats(driver);
    expect(stats.inRoute, 3);
    expect(stats.redeliver, 1);
    expect(stats.delivered, 2);
    expect(stats.cancelled, 1);
    expect(stats.total, 3 + 1 + 0 + 2 + 2 + 1);
    // (30-8) + (20-7) = 35
    expect(stats.earnings, 35);
  });
}
