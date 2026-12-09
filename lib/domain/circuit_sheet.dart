import '../models/commande_model.dart';
import 'gouvernorat_groups.dart';

/// Columns of the paper delivery sheet (web `CIRCUIT_COLUMNS`) — no ville.
const kCircuitColumns = <({String key, String label})>[
  (key: 'expediteur', label: 'Expéditeur'),
  (key: 'adresse', label: 'Adresse'),
  (key: 'gouv', label: 'Gouv'),
  (key: 'phone', label: 'Téléphone'),
  (key: 'total', label: 'Total TTC (7% TVA)'),
  (key: 'article', label: 'Nom Article'),
  (key: 'description', label: 'Description'),
  (key: 'remarques', label: 'Remarques'),
];

/// Relative flex widths matching the web circuit PDF.
const kCircuitColumnFlex = <String, double>{
  'expediteur': 1.4,
  'adresse': 1.75,
  'gouv': 1,
  'phone': 1,
  'total': 0.95,
  'article': 1.1,
  'description': 0.95,
  'remarques': 0.9,
};

/// Soft cap so the bon de livraison starts a new page every 8 colis.
const kCircuitRowsPerPage = 8;

List<List<T>> chunkCircuitOrders<T>(
  List<T> orders, {
  int size = kCircuitRowsPerPage,
}) {
  final pageSize = size < 1 ? 1 : size;
  if (orders.isEmpty) return [<T>[]];
  final pages = <List<T>>[];
  for (var i = 0; i < orders.length; i += pageSize) {
    final end = i + pageSize > orders.length ? orders.length : i + pageSize;
    pages.add(orders.sublist(i, end));
  }
  return pages;
}

/// Bon de livraison number as printed: 1 → BL0001, 2749 → BL2749.
String formatBonLivraison(int id) {
  final n = id.truncate();
  final raw = n.abs().toString();
  if (raw.length >= 4) return 'BL$raw';
  return 'BL${raw.padLeft(4, '0')}';
}

/// Millimes with a comma, as on the printed sheet: 80 → 80,000.
String formatCircuitAmount(num value) {
  return value.toDouble().toStringAsFixed(3).replaceAll('.', ',');
}

/// Split multi-number phones (`29544521/97122645`) onto separate lines.
String formatCircuitPhone(String raw) {
  final parts = raw
      .split(RegExp(r'[/|,;]+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty);
  return parts.join('\n');
}

String circuitCell(CommandeModel order, String key) {
  switch (key) {
    case 'expediteur':
      return order.expediteurName;
    case 'adresse':
      return order.clientAdresse;
    case 'gouv':
      return displayGouvernorat(order.clientGouvernorat, unknownLabel: '');
    case 'phone':
      return formatCircuitPhone(order.clientTelephone);
    case 'total':
      return formatCircuitAmount(order.produitPrixTotal);
    case 'article':
      return order.produitNom;
    case 'description':
      return '';
    case 'remarques':
      return order.reason?.trim() ?? '';
    default:
      return '';
  }
}

/// Same route order as web: canonical gouvernorat then ville.
List<CommandeModel> sortCircuitOrders(Iterable<CommandeModel> orders) {
  final rows = [...orders];
  rows.sort((a, b) {
    final byGov = gouvernoratSortKey(a.clientGouvernorat).compareTo(
      gouvernoratSortKey(b.clientGouvernorat),
    );
    if (byGov != 0) return byGov;
    return a.clientVille.toLowerCase().compareTo(b.clientVille.toLowerCase());
  });
  return rows;
}
