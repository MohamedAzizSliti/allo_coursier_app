import 'package:allo_coursier_app/domain/dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('dayRange uses calendar-day UTC midnight bounds (not local→UTC)', () {
    // Afternoon local must not change the calendar day key.
    final range = dayRange(DateTime(2026, 10, 2, 15, 30));
    expect(range.deliveryFrom, '2026-10-02T00:00:00.000Z');
    expect(range.deliveryTo, '2026-10-03T00:00:00.000Z');
  });

  test('dayRange keeps the picked day east of Greenwich', () {
    // Tunisia UTC+1: local midnight → toUtc() would become the previous day.
    final range = dayRange(DateTime(2026, 11, 30));
    expect(range.deliveryFrom, '2026-11-30T00:00:00.000Z');
    expect(range.deliveryTo, '2026-12-01T00:00:00.000Z');
  });
}
