import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:allo_coursier_app/services/pdf_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('buildOrdersPdfDocument adds one A4 page per commande', () async {
    final orders = [
      const CommandeModel(
        id: '88525',
        clientNom: 'Test',
        clientTelephone: '21212121',
        clientAdresse: 'bahdra dar',
        clientVille: 'Bir Ben Cherifa',
        clientGouvernorat: 'Kef',
        produitNom: 'kaak, baklawa',
        produitPrixTotal: 485,
        fraisLivraison: 11,
        expediteurName: 'sers',
        produitList: [
          {'name': 'kaak', 'quantity': 6, 'pricePerKilo': 35},
          {'name': 'baklawa', 'quantity': 5, 'pricePerKilo': 55},
        ],
      ),
      const CommandeModel(
        id: '88526',
        clientNom: 'Autre',
        produitNom: 'gateau',
        produitPrixTotal: 100,
        fraisLivraison: 8,
        expediteurName: 'sers',
      ),
    ];

    final doc = await buildOrdersPdfDocument(
      orders,
      resolveExpediteur: false,
    );
    expect(doc.document.pdfPageList.pages, hasLength(2));
    final bytes = await doc.save();
    expect(bytes.take(5), [0x25, 0x50, 0x44, 0x46, 0x2d]); // %PDF-
    expect(bytes.length, greaterThan(500));
  });
}
