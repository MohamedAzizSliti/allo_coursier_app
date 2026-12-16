import '../domain/colis_payout.dart';
import 'commande_model.dart';
import 'parcel_status.dart';
import 'user_model.dart';

/// Same rule as the web livreur portal: a parcel belongs to the driver only
/// when it is on the vehicle assigned to that driver.
bool isAssignedToDriver(CommandeModel parcel, {required UserModel driver}) {
  final vehicle = driver.vehicleId?.trim();
  final parcelVehicle = parcel.vehicleId?.trim();
  return vehicle != null &&
      vehicle.isNotEmpty &&
      parcelVehicle != null &&
      parcelVehicle.isNotEmpty &&
      parcelVehicle == vehicle;
}

class DriverDayStats {
  const DriverDayStats({
    required this.rows,
    required this.inRoute,
    required this.delivered,
    required this.cancelled,
    required this.redeliver,
    required this.retour,
    required this.earnings,
    int? total,
  }) : total = total ?? rows.length;

  final List<CommandeModel> rows;
  final int inRoute;
  final int delivered;
  final int cancelled;
  final int redeliver;
  final int retour;
  final double earnings;
  final int total;

  factory DriverDayStats.fromRows(List<CommandeModel> rows) {
    var inRoute = 0;
    var delivered = 0;
    var cancelled = 0;
    var redeliver = 0;
    var retour = 0;
    var earnings = 0.0;
    for (final row in rows) {
      switch (parseParcelStatus(row.status)) {
        case ParcelStatus.enRoute:
          inRoute++;
        case ParcelStatus.livrer:
          delivered++;
          earnings += orderNetCredit(row);
        case ParcelStatus.annuler:
          cancelled++;
        case ParcelStatus.relivrer:
          redeliver++;
        case ParcelStatus.retour:
          retour++;
        default:
          break;
      }
    }
    return DriverDayStats(
      rows: rows,
      inRoute: inRoute,
      delivered: delivered,
      cancelled: cancelled,
      redeliver: redeliver,
      retour: retour,
      earnings: earnings,
    );
  }

  /// Counts from API `total` (pageSize 1) + earnings from Livré rows only.
  factory DriverDayStats.fromCounts({
    required int inRoute,
    required int delivered,
    required int cancelled,
    required int redeliver,
    required int retour,
    required int enDepot,
    required double earnings,
  }) {
    return DriverDayStats(
      rows: const [],
      inRoute: inRoute,
      delivered: delivered,
      cancelled: cancelled,
      redeliver: redeliver,
      retour: retour,
      earnings: earnings,
      total: inRoute + delivered + cancelled + redeliver + retour + enDepot,
    );
  }
}
