import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('buildCreateCommandeBody includes web-style place ids when set', () {
    final body = buildCreateCommandeBody(
      expediteurId: '3',
      clientNom: 'Sami',
      clientTelephone: '20111222',
      clientGouvernorat: 'Sfax',
      clientAdresse: 'Rue 1',
      clientVille: 'Sakiet Ezzit',
      produitNom: 'kaak',
      produitPrixTotal: 40,
      produitFragile: false,
      produitOuvrirAvantPaiement: false,
      products: const [
        {'name': 'kaak', 'quantity': 2.0, 'pricePerKilo': 20.0},
      ],
      categoryId: '23',
      villeId: '99',
    );

    expect(body['client_gouvernorat'], 'Sfax');
    expect(body['client_ville'], 'Sakiet Ezzit');
    expect(body['place'], {'categoryId': '23', 'villeId': '99'});
  });

  test('buildCreateCommandeBody omits place when ids missing', () {
    final body = buildCreateCommandeBody(
      expediteurId: '3',
      clientNom: 'Sami',
      clientTelephone: '20111222',
      clientGouvernorat: 'Sfax',
      clientAdresse: 'Rue 1',
      clientVille: 'Sfax',
      produitNom: 'kaak',
      produitPrixTotal: 40,
      produitFragile: false,
      produitOuvrirAvantPaiement: false,
      products: const [],
    );
    expect(body.containsKey('place'), isFalse);
  });

  test('buildCreateCommandeBody sends preferred delivery_date', () {
    final body = buildCreateCommandeBody(
      expediteurId: '3',
      clientNom: 'Sami',
      clientTelephone: '20111222',
      clientGouvernorat: 'Gafsa',
      clientAdresse: 'Rue 1',
      clientVille: 'Gafsa',
      produitNom: 'huile',
      produitPrixTotal: 40,
      produitFragile: false,
      produitOuvrirAvantPaiement: false,
      products: const [],
      deliveryDate: '2026-11-11',
    );
    expect(body['delivery_date'], '2026-11-11');
  });

  test('buildCreateCommandeBody sends gratuit flags and both client numbers', () {
    final body = buildCreateCommandeBody(
      expediteurId: '3',
      clientNom: 'Sami',
      clientTelephone: '22111333 / 98765432',
      clientGouvernorat: 'Sfax',
      clientAdresse: 'Rue 1',
      clientVille: 'Sakiet Ezzit',
      produitNom: 'huile',
      produitPrixTotal: 0,
      produitFragile: true,
      produitOuvrirAvantPaiement: true,
      products: const [
        {'name': 'huile', 'quantity': 2.0, 'pricePerKilo': 15.0},
      ],
      colisGratuite: true,
      clientPaieLivraisonSeulement: false,
      clientTelephone2: '98765432',
    );
    expect(body['produit_fragile'], isTrue);
    expect(body['produit_ouvrir_avant_paiement'], isTrue);
    expect(body['colis_gratuite'], isTrue);
    expect(body['client_paie_livraison_seulement'], isFalse);
    expect(body['client_telephone'], '22111333 / 98765432');
    expect(body['client_telephone_2'], '98765432');
  });
}
