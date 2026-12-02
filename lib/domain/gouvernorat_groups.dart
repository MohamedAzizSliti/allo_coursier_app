import '../models/commande_model.dart';
import 'gouvernorat_canon.dart';

/// One gouvernorat bucket for delivery lists (web `groupCircuit` shape).
class GouvernoratOrderGroup {
  const GouvernoratOrderGroup({
    required this.gouvernorat,
    required this.orders,
  });

  final String gouvernorat;
  final List<CommandeModel> orders;

  int get count => orders.length;
}

String displayGouvernorat(String raw, {required String unknownLabel}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return unknownLabel;
  return canonicalGouvernorat(trimmed) ?? trimmed;
}

/// Stable sort key shared by UI groups and circuit PDF route order.
String gouvernoratSortKey(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '\uFFFF';
  return (canonicalGouvernorat(trimmed) ?? trimmed).toLowerCase();
}

/// Group + sort by gouvernorat (fr), then ville within each group.
List<GouvernoratOrderGroup> groupOrdersByGouvernorat(
  Iterable<CommandeModel> orders, {
  required String unknownLabel,
}) {
  final buckets = <String, List<CommandeModel>>{};
  for (final order in orders) {
    final key = displayGouvernorat(
      order.clientGouvernorat,
      unknownLabel: unknownLabel,
    );
    buckets.putIfAbsent(key, () => []).add(order);
  }

  final keys = buckets.keys.toList()
    ..sort((a, b) {
      if (a == unknownLabel && b != unknownLabel) return 1;
      if (b == unknownLabel && a != unknownLabel) return -1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });

  return [
    for (final key in keys)
      GouvernoratOrderGroup(
        gouvernorat: key,
        orders: () {
          final rows = [...buckets[key]!];
          rows.sort(
            (a, b) =>
                a.clientVille.toLowerCase().compareTo(b.clientVille.toLowerCase()),
          );
          return rows;
        }(),
      ),
  ];
}
