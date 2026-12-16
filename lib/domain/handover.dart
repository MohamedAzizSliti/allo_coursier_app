import '../models/commande_model.dart';

/// Fixed cancellation penalty charged to the expéditeur (DT).
/// Matches web `CANCELLATION_FEE_DT`.
const double kCancellationFeeDt = 2;

/// Fixed fee when a cancelled parcel is settled — ignores delivery fee amount.
double cancellationFee([num? fraisLivraison]) {
  // Kept for call-site compatibility with web `cancellationFee(frais)`.
  assert(fraisLivraison == null || fraisLivraison.isFinite);
  return kCancellationFeeDt;
}

class HandoverTotals {
  const HandoverTotals({
    required this.totalCollected,
    required this.totalDeliveryFees,
    required this.cancellationFees,
  });

  final double totalCollected;
  final double totalDeliveryFees;
  final double cancellationFees;
}

HandoverTotals paymentTotals(Iterable<CommandeModel> orders) {
  var collected = 0.0;
  var fees = 0.0;
  var cancelled = 0.0;
  for (final order in orders) {
    if (order.status == 'Livrer') {
      collected += order.produitPrixTotal;
      fees += order.fraisLivraison;
    } else if (order.status == 'Annuler') {
      cancelled += cancellationFee(order.fraisLivraison);
    }
  }
  return HandoverTotals(
    totalCollected: (collected * 1000).round() / 1000,
    totalDeliveryFees: (fees * 1000).round() / 1000,
    cancellationFees: (cancelled * 1000).round() / 1000,
  );
}

/// Unpaid delivered parcels and unpaid cancellations (fixed fee always applies).
List<String> paymentOrderIds(Iterable<CommandeModel> orders) {
  return [
    for (final order in orders)
      if (!order.paid &&
          (order.status == 'Livrer' || order.status == 'Annuler'))
        order.id,
  ];
}
