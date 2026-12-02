import 'package:allo_coursier_app/models/activity_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ActivityModel.fromJson reads camelCase API shape', () {
    final row = ActivityModel.fromJson({
      'id': '9',
      'createdAt': '2026-11-13T12:00:00.000Z',
      'actorId': '3',
      'actorName': 'Sara',
      'actorRole': 'agent',
      'action': 'created',
      'orderId': '100',
      'summary': 'HT100 · Créé',
    });
    expect(row.id, '9');
    expect(row.actorName, 'Sara');
    expect(row.actorRole, 'agent');
    expect(row.orderId, '100');
  });

  test('ActivityModel.fromJson accepts snake_case fallbacks', () {
    final row = ActivityModel.fromJson({
      'id': 2,
      'created_at': '2026-01-01T00:00:00.000Z',
      'actor_name': 'Ali',
      'actor_role': 'admin',
      'action': 'updated',
      'order_id': 5,
      'summary': 'note',
    });
    expect(row.id, '2');
    expect(row.actorName, 'Ali');
    expect(row.orderId, '5');
  });
}
