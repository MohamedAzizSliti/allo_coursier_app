import 'delivery_fee.dart';

class OrderProductLine {
  const OrderProductLine({
    required this.name,
    required this.quantity,
    required this.pricePerKilo,
  });

  final String name;
  final double quantity;
  final double pricePerKilo;
}

class OrderPricing {
  const OrderPricing({
    required this.productsTotal,
    required this.totalQuantity,
    required this.deliveryFee,
    required this.totalPrice,
  });

  final double productsTotal;
  final double totalQuantity;
  final double deliveryFee;
  final double totalPrice;
}

double _roundDt(num value) {
  final n = value.isFinite ? value.toDouble() : 0;
  return (n * 1000).round() / 1000;
}

/// Same COD rules as web `computeOrderPricing`.
OrderPricing computeOrderPricing({
  required List<OrderProductLine> products,
  required String gouvernorat,
  double? zoneTarif,
  required bool colisGratuite,
  required bool clientPaieLivraisonSeulement,
}) {
  var productsTotal = 0.0;
  var totalQuantity = 0.0;
  for (final product in products) {
    final quantity = product.quantity.isFinite ? product.quantity : 0.0;
    final price = product.pricePerKilo.isFinite ? product.pricePerKilo : 0.0;
    productsTotal += quantity * price;
    totalQuantity += quantity;
  }
  productsTotal = _roundDt(productsTotal);
  totalQuantity = _roundDt(totalQuantity);
  final deliveryFee = zoneTarif == null && gouvernorat.trim().isEmpty
      ? 0.0
      : deliveryFeeFor(
          gouvernorat: gouvernorat,
          kg: totalQuantity,
          tarif: zoneTarif,
        );

  final double totalPrice;
  if (colisGratuite) {
    totalPrice = 0;
  } else if (clientPaieLivraisonSeulement) {
    totalPrice = deliveryFee;
  } else {
    totalPrice = _roundDt(productsTotal + deliveryFee);
  }

  return OrderPricing(
    productsTotal: productsTotal,
    totalQuantity: totalQuantity,
    deliveryFee: deliveryFee,
    totalPrice: totalPrice,
  );
}
