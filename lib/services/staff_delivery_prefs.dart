import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const _vehicleKey = 'allo-coursier:staff:vehicle-id';
const _dateKey = 'allo-coursier:staff:delivery-date';

class StaffDeliveryPrefs {
  const StaffDeliveryPrefs({
    this.vehicleId = '',
    this.dateValue = '',
  });

  final String vehicleId;
  final String dateValue;
}

/// Storage backend so unit tests can avoid the platform secure-storage plugin.
abstract class StaffDeliveryStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureStaffDeliveryStore implements StaffDeliveryStore {
  SecureStaffDeliveryStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemoryStaffDeliveryStore implements StaffDeliveryStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

/// Persistent last vehicle + delivery day for staff confirm / circuit flows.
class StaffDeliveryPrefsService {
  StaffDeliveryPrefsService({StaffDeliveryStore? store})
      : _store = store ?? SecureStaffDeliveryStore();

  final StaffDeliveryStore _store;

  static final StaffDeliveryPrefsService instance =
      StaffDeliveryPrefsService();

  Future<StaffDeliveryPrefs> read() async {
    final vehicleId = (await _store.read(_vehicleKey))?.trim() ?? '';
    final dateValue = (await _store.read(_dateKey))?.trim() ?? '';
    return StaffDeliveryPrefs(vehicleId: vehicleId, dateValue: dateValue);
  }

  Future<void> write({String? vehicleId, String? dateValue}) async {
    if (vehicleId != null) {
      final trimmed = vehicleId.trim();
      if (trimmed.isEmpty) {
        await _store.delete(_vehicleKey);
      } else {
        await _store.write(_vehicleKey, trimmed);
      }
    }
    if (dateValue != null) {
      final trimmed = dateValue.trim();
      if (trimmed.isEmpty) {
        await _store.delete(_dateKey);
      } else {
        await _store.write(_dateKey, trimmed);
      }
    }
  }
}
