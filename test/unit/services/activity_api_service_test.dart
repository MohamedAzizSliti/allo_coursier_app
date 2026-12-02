import 'package:allo_coursier_app/services/activity_api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/mock_api.dart';

void main() {
  test('list hits /activity with role and page', () async {
    final api = createMockApi((options) {
      expect(options.path, '/activity');
      expect(options.queryParameters['role'], 'delivery_person');
      expect(options.queryParameters['page'], 1);
      expect(options.queryParameters['pageSize'], 25);
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok({
          'rows': [
            {
              'id': '7',
              'createdAt': '2026-11-13T10:00:00.000Z',
              'actorName': 'Karim',
              'actorRole': 'delivery_person',
              'action': 'updated',
              'orderId': '42',
              'summary': 'HT42 · Statut → En route',
            },
          ],
          'total': 1,
        }),
      );
    });

    final page = await ActivityApiService(api).list(
      role: 'delivery_person',
      page: 1,
    );
    expect(page.total, 1);
    expect(page.rows.single.actorName, 'Karim');
    expect(page.rows.single.orderId, '42');
  });

  test('list omits role when all', () async {
    final api = createMockApi((options) {
      expect(options.queryParameters.containsKey('role'), isFalse);
      return Response(
        requestOptions: options,
        statusCode: 200,
        data: ok({'rows': <dynamic>[], 'total': 0}),
      );
    });
    final page = await ActivityApiService(api).list(role: 'all');
    expect(page.rows, isEmpty);
  });
}
