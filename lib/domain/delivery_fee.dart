/// Published delivery prices used by the landing page, order form and API.
const kStandardDeliveryFee = 8.0;
const kRemoteDeliveryFee = 9.0;
const kHeavyParcelThresholdKg = 10.0;
const kHeavyParcelFeePerKg = 1.0;

const kStandardGovernorates = {
  'Tunis',
  'Ariana',
  'Ben Arous',
  'Manouba',
  'Zaghouan',
  'Nabeul',
  'Bizerte',
  'Sousse',
  'Monastir',
  'Mahdia',
  'Sfax',
  'Beja',
  'Jendouba',
  'Le Kef',
  'Siliana',
};

double _roundDt(num value) {
  final n = value.isFinite ? value.toDouble() : 0;
  return (n * 1000).round() / 1000;
}

/// Zone price up to 10 kg, then 1 DT per kg for the whole weight.
///
/// Prefer [tarif] from the référentiel when the picker supplies it so accents /
/// renames do not flip the zone. Fall back to the published name table.
/// Empty weight / no zone → 0 (same as web `computeDeliveryFee`).
double deliveryFeeFor({
  required String gouvernorat,
  required double kg,
  double? tarif,
}) {
  if (kg <= 0) return 0;
  if (kg > kHeavyParcelThresholdKg) {
    return _roundDt(kg * kHeavyParcelFeePerKg);
  }
  if (tarif != null) return _roundDt(tarif);
  if (gouvernorat.trim().isEmpty) return 0;
  return kStandardGovernorates.contains(gouvernorat)
      ? kStandardDeliveryFee
      : kRemoteDeliveryFee;
}

/// Fee already stored on a ticket (web `resolveDeliveryFee` / SQL
/// `app.ticket_delivery_fee`): ≤10 kg → live category tarif; >10 kg → stored
/// colis.frais (1 DT/kg), else kg × 1.
double resolveDeliveryFee({
  required double totalKg,
  double? categoryTarif,
  double? storedFrais,
}) {
  final kg = totalKg.isFinite ? totalKg : 0.0;
  if (kg > kHeavyParcelThresholdKg) {
    if (storedFrais != null && storedFrais.isFinite) return _roundDt(storedFrais);
    return _roundDt(kg * kHeavyParcelFeePerKg);
  }
  if (categoryTarif != null && categoryTarif.isFinite) return _roundDt(categoryTarif);
  if (storedFrais != null && storedFrais.isFinite) return _roundDt(storedFrais);
  return 0;
}
