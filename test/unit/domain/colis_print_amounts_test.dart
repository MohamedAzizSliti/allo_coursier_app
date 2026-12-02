import 'package:allo_coursier_app/domain/colis_print_amounts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('splits 100 DT total with 8 DT fee into commande 73 / 19% / fee', () {
    final amounts = colisPrintAmounts(100, 8);
    expect(amounts.commande, 73);
    expect(amounts.tax19, 19);
    expect(amounts.fee, 8);
    expect(amounts.total, 100);
  });

  test('never returns a negative commande', () {
    expect(colisPrintAmounts(10, 20).commande, 0);
  });
}
