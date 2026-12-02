import 'package:allo_coursier_app/domain/gouvernorat_groups.dart';
import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:flutter_test/flutter_test.dart';

CommandeModel _order({
  required String id,
  required String gov,
  String ville = 'Centre',
}) {
  return CommandeModel(
    id: id,
    clientNom: 'Client',
    clientTelephone: '20000000',
    clientGouvernorat: gov,
    clientAdresse: 'Adresse',
    clientVille: ville,
    produitNom: 'Colis',
    produitPrixTotal: 10,
  );
}

void main() {
  test('groups by canonical gouvernorat and sorts keys', () {
    final groups = groupOrdersByGouvernorat(
      [
        _order(id: '1', gov: 'zaghouan', ville: 'Fahs'),
        _order(id: '2', gov: 'Tunis', ville: 'Bab'),
        _order(id: '3', gov: 'Zaghouan', ville: 'Ain'),
        _order(id: '4', gov: '', ville: 'X'),
      ],
      unknownLabel: 'Unknown',
    );

    expect(groups.map((g) => g.gouvernorat).toList(), [
      'Tunis',
      'Zaghouan',
      'Unknown',
    ]);
    expect(groups[1].count, 2);
    expect(groups[1].orders.map((o) => o.clientVille).toList(), [
      'Ain',
      'Fahs',
    ]);
  });
}
