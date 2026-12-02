import 'api_client.dart';

class TransactionItem {
  final String id;
  final double montant;
  final String type;
  final DateTime date;
  final String expediteurId;
  final String? ticketId;

  const TransactionItem({
    required this.id,
    required this.montant,
    required this.type,
    required this.date,
    this.expediteurId = '',
    this.ticketId,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    return TransactionItem(
      id: json['id']?.toString() ?? '',
      montant: (json['montant'] as num?)?.toDouble() ?? 0,
      type: json['type'] as String? ?? 'inconnu',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      expediteurId: json['expediteur_id']?.toString() ??
          json['expediteurId']?.toString() ??
          '',
      ticketId: json['ticketId']?.toString() ?? json['ticket_id']?.toString(),
    );
  }
}

class TransactionApiService {
  TransactionApiService([AlloApi? api]) : _api = api ?? AlloApi.instance;

  final AlloApi _api;

  /// GET /transactions — confirmed on live API (403 without auth).
  Future<List<TransactionItem>> listTransactions({String? expediteurId}) async {
    final query = <String, dynamic>{
      if (expediteurId != null && expediteurId.trim().isNotEmpty)
        'expediteurId': expediteurId.trim(),
    };
    final list = await _api.getList(
      '/transactions',
      query.isEmpty ? null : query,
    );
    return list
        .map((e) => TransactionItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// GET /transactions/:id/tickets — colis linked to a ledger movement.
  Future<List<String>> ticketIdsForMovement(
    String transactionId, {
    String? expediteurId,
  }) async {
    final query = <String, dynamic>{
      if (expediteurId != null && expediteurId.trim().isNotEmpty)
        'expediteurId': expediteurId.trim(),
    };
    final data = await _api.get(
      '/transactions/$transactionId/tickets',
      query.isEmpty ? null : query,
      true,
    );
    final raw = data['ticketIds'];
    if (raw is! List) return const [];
    return [
      for (final id in raw)
        if (id != null && id.toString().trim().isNotEmpty) id.toString().trim(),
    ];
  }
}
