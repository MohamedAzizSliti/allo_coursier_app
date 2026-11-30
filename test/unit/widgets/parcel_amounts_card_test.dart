import 'package:allo_coursier_app/widgets/parcel_amounts_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ParcelAmountLines total is COD — fee is not added twice', () {
    const lines = ParcelAmountLines(colisPrice: 28, deliveryFee: 8);
    expect(lines.productsTotal, 20);
    expect(lines.total, 28);
    expect(lines.total, isNot(equals(28 + 8)));
  });

  test('orderNetCredit path: COD minus fee once equals products', () {
    const lines = ParcelAmountLines(colisPrice: 103, deliveryFee: 8);
    expect(lines.productsTotal, 95);
    expect(lines.total, 103);
  });
}
