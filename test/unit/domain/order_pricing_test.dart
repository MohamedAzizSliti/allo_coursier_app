import 'package:allo_coursier_app/domain/order_pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const products = [
    OrderProductLine(name: 'Huile', quantity: 2, pricePerKilo: 15),
  ];

  test('COD is products plus the zone fee', () {
    final pricing = computeOrderPricing(
      products: products,
      gouvernorat: 'Sfax',
      zoneTarif: 8,
      colisGratuite: false,
      clientPaieLivraisonSeulement: false,
    );
    expect(pricing.productsTotal, 30);
    expect(pricing.deliveryFee, 8);
    expect(pricing.totalPrice, 38);
  });

  test('gratuit sets the client total to zero and keeps the delivery fee', () {
    final pricing = computeOrderPricing(
      products: products,
      gouvernorat: 'Sfax',
      zoneTarif: 8,
      colisGratuite: true,
      clientPaieLivraisonSeulement: true,
    );
    expect(pricing.deliveryFee, 8);
    expect(pricing.totalPrice, 0);
  });

  test('heavy parcel shows no fee before a destination is chosen', () {
    final pricing = computeOrderPricing(
      products: const [
        OrderProductLine(name: 'Carton', quantity: 12, pricePerKilo: 5),
      ],
      gouvernorat: '',
      colisGratuite: false,
      clientPaieLivraisonSeulement: false,
    );
    expect(pricing.deliveryFee, 0);
    expect(pricing.totalPrice, 60);
  });

  test('fee-only leaves the client paying the delivery fee', () {
    final pricing = computeOrderPricing(
      products: products,
      gouvernorat: 'Sfax',
      zoneTarif: 8,
      colisGratuite: false,
      clientPaieLivraisonSeulement: true,
    );
    expect(pricing.productsTotal, 30);
    expect(pricing.totalPrice, 8);
  });
}
