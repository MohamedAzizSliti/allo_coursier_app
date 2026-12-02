import 'package:allo_coursier_app/domain/ledger_transactions.dart';
import 'package:allo_coursier_app/services/transaction_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionItem _tx({
  required String id,
  required String type,
  String? ticketId,
  DateTime? date,
}) {
  return TransactionItem(
    id: id,
    montant: 10,
    type: type,
    date: date ?? DateTime.utc(2026, 11, 1),
    expediteurId: '3',
    ticketId: ticketId,
  );
}

void main() {
  test('credit/depot returns its ticket id', () {
    final tx = _tx(id: '1', type: 'depot', ticketId: '101');
    expect(ticketIdsForTransaction(tx, [tx]), ['101']);
  });

  test('retrait collects credits since previous retrait', () {
    final rows = [
      _tx(id: '1', type: 'depot', ticketId: '101', date: DateTime.utc(2026, 11, 1)),
      _tx(id: '2', type: 'retrait', date: DateTime.utc(2026, 11, 2)),
      _tx(id: '3', type: 'depot', ticketId: '102', date: DateTime.utc(2026, 11, 3)),
      _tx(id: '4', type: 'penalite', ticketId: '103', date: DateTime.utc(2026, 11, 4)),
      _tx(id: '5', type: 'retrait', date: DateTime.utc(2026, 11, 5)),
    ];
    expect(ticketIdsForTransaction(rows[4], rows), ['102', '103']);
    expect(ticketIdsForTransaction(rows[1], rows), ['101']);
  });
}
