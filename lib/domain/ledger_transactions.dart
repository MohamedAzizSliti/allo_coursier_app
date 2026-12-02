import '../services/transaction_api_service.dart';

/// Colis linked to a ledger row (web `ticketIdsForTransaction`).
/// - credit / pénalité: the single ticket on the movement
/// - retrait: credits between the previous retrait and this one
List<String> ticketIdsForTransaction(
  TransactionItem tx,
  List<TransactionItem> all,
) {
  final direct = tx.ticketId?.trim();
  if (direct != null && direct.isNotEmpty) return [direct];
  if (tx.type != 'retrait') return const [];

  // If expediteurId is missing on rows, still use the full list (API-scoped).
  final scope = tx.expediteurId.trim();
  final chronological = all
      .where((row) => scope.isEmpty || row.expediteurId == scope)
      .toList()
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });

  final index = chronological.indexWhere((row) => row.id == tx.id);
  if (index < 0) return const [];

  var start = 0;
  for (var i = index - 1; i >= 0; i -= 1) {
    if (chronological[i].type == 'retrait') {
      start = i + 1;
      break;
    }
  }

  final ids = <String>{};
  for (final row in chronological.sublist(start, index)) {
    final creditLike = row.type == 'depot' ||
        row.type == 'credit' ||
        row.type == 'penalite';
    if (creditLike && (row.ticketId?.trim().isNotEmpty ?? false)) {
      ids.add(row.ticketId!.trim());
    }
  }
  return ids.toList();
}
