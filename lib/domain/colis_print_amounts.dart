/// Share of the COD total shown as “19%” on the printed bordereau.
const kColisPrintTaxRate = 0.19;

/// Bordereau money lines matching web `colisPrintAmounts`.
({double commande, double tax19, double fee, double total}) colisPrintAmounts(
  num totalRaw,
  num feeRaw,
) {
  final total = _roundDt(totalRaw.toDouble());
  final fee = _roundDt(feeRaw.toDouble() < 0 ? 0 : feeRaw.toDouble());
  final tax19 = _roundDt(total * kColisPrintTaxRate);
  final commande = _roundDt((total - tax19 - fee).clamp(0, double.infinity));
  return (commande: commande, tax19: tax19, fee: fee, total: total);
}

double _roundDt(double value) => (value * 1000).round() / 1000;
