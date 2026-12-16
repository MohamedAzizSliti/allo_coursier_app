import 'package:allo_coursier_app/services/staff_delivery_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryStaffDeliveryStore store;
  late StaffDeliveryPrefsService prefs;

  setUp(() {
    store = MemoryStaffDeliveryStore();
    prefs = StaffDeliveryPrefsService(store: store);
  });

  test('empty by default', () async {
    final current = await prefs.read();
    expect(current.vehicleId, '');
    expect(current.dateValue, '');
  });

  test('writes and reads vehicle and date', () async {
    await prefs.write(vehicleId: '29', dateValue: '2026-12-15');
    final current = await prefs.read();
    expect(current.vehicleId, '29');
    expect(current.dateValue, '2026-12-15');
  });

  test('partial write keeps other field', () async {
    await prefs.write(vehicleId: '29', dateValue: '2026-12-01');
    await prefs.write(dateValue: '2026-12-15');
    final current = await prefs.read();
    expect(current.vehicleId, '29');
    expect(current.dateValue, '2026-12-15');
  });

  test('blank vehicle clears vehicle only', () async {
    await prefs.write(vehicleId: '29', dateValue: '2026-12-01');
    await prefs.write(vehicleId: '');
    final current = await prefs.read();
    expect(current.vehicleId, '');
    expect(current.dateValue, '2026-12-01');
  });
}
