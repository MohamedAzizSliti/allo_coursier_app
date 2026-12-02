import 'package:allo_coursier_app/domain/driver_calendar.dart';
import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('monthCalendarDays starts on Monday and covers Nov 2026', () {
    final days = monthCalendarDays(DateTime(2026, 11, 1));
    expect(days.first.weekday, DateTime.monday);
    expect(days.last.weekday, DateTime.sunday);
    expect(days.any((d) => d.year == 2026 && d.month == 11 && d.day == 24), isTrue);
  });

  test('countDeliveriesByDay and isDeliveryOnDay use yyyy-MM-dd keys', () {
    const orders = [
      CommandeModel(id: '1', deliveryDate: '2026-11-24T00:00:00.000Z'),
      CommandeModel(id: '2', deliveryDate: '2026-11-24'),
      CommandeModel(id: '3', deliveryDate: '2026-11-25T00:00:00.000Z'),
    ];
    final counts = countDeliveriesByDay(orders);
    expect(counts['2026-11-24'], 2);
    expect(counts['2026-11-25'], 1);
    expect(isDeliveryOnDay(orders[0], DateTime(2026, 11, 24)), isTrue);
    expect(isDeliveryOnDay(orders[0], DateTime(2026, 11, 25)), isFalse);
  });
}
