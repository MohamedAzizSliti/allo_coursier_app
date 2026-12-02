import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/colis_payout.dart';
import '../../domain/ledger_transactions.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../services/api_client.dart';
import '../../services/commande_api_service.dart';
import '../../services/session_controller.dart';
import '../../services/transaction_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import 'order_details_screen.dart';

/// Expéditeur ledger — same layout as web `/dashboard/transactions`.
class LedgerTransactionsPage extends StatefulWidget {
  const LedgerTransactionsPage({super.key});

  @override
  State<LedgerTransactionsPage> createState() => _LedgerTransactionsPageState();
}

class _LedgerTransactionsPageState extends State<LedgerTransactionsPage> {
  final _api = TransactionApiService();
  List<TransactionItem> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _api.listTransactions();
      if (!mounted) return;
      // Newest first — same as web list.
      rows.sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.s.cannotLoadTransactions;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.s.cannotLoadTransactions;
      });
    }
  }

  String _typeLabel(AppStrings s, String type) {
    switch (type) {
      case 'depot':
      case 'credit':
        return s.txDeposit;
      case 'penalite':
        return s.txPenalty;
      case 'retrait':
        return s.txWithdraw;
      case 'ajustement':
        return s.txAdjustment;
      default:
        return type;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final money = NumberFormat.currency(symbol: '', decimalDigits: 2);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorBanner(message: _error!, onRetry: _load);
    }
    if (_rows.isEmpty) {
      return EmptyState(
        message: s.noTransactions,
        icon: Icons.receipt_long_outlined,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.brand,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final tx = _rows[index];
          final debit = tx.montant < 0;
          final color = debit ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
          return Material(
            color: Colors.white,
            elevation: 2,
            shadowColor: Colors.black12,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LedgerTransactionDetailScreen(
                      transactionId: tx.id,
                      all: _rows,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Icon(
                      debit
                          ? Icons.arrow_circle_up_rounded
                          : Icons.arrow_circle_down_rounded,
                      size: 36,
                      color: color,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.txAmountLabel} ${money.format(tx.montant)} DT',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppColors.espresso,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${s.txTypeLabel} ${_typeLabel(s, tx.type)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          Text(
                            '${s.txDateLabel} ${DateFormat('dd/MM/yyyy HH:mm').format(tx.date.toLocal())}',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: Colors.grey.shade500,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Standalone route (from Mon argent link).
class LedgerTransactionsScreen extends StatelessWidget {
  const LedgerTransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        title: Text(s.myTransactions),
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
      ),
      body: const LedgerTransactionsPage(),
    );
  }
}

class LedgerTransactionDetailScreen extends StatefulWidget {
  const LedgerTransactionDetailScreen({
    super.key,
    required this.transactionId,
    required this.all,
  });

  final String transactionId;
  final List<TransactionItem> all;

  @override
  State<LedgerTransactionDetailScreen> createState() =>
      _LedgerTransactionDetailScreenState();
}

class _LedgerTransactionDetailScreenState
    extends State<LedgerTransactionDetailScreen> {
  final _commandes = CommandeApiService();
  final _transactions = TransactionApiService();
  List<String> _ticketIds = [];
  List<CommandeModel> _orders = [];
  bool _loading = true;

  TransactionItem? get _tx {
    for (final row in widget.all) {
      if (row.id == widget.transactionId) return row;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<List<String>> _resolveTicketIds(TransactionItem tx) async {
    try {
      final fromApi = await _transactions.ticketIdsForMovement(tx.id);
      if (fromApi.isNotEmpty) return fromApi;
    } catch (_) {
      // Endpoint may not be deployed yet — fall back to local ledger math.
    }
    return ticketIdsForTransaction(tx, widget.all);
  }

  Future<void> _loadOrders() async {
    final tx = _tx;
    if (tx == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final ids = await _resolveTicketIds(tx);
      if (!mounted) return;
      if (ids.isEmpty) {
        setState(() {
          _ticketIds = [];
          _orders = [];
          _loading = false;
        });
        return;
      }
      final rows = <CommandeModel>[];
      for (final id in ids) {
        try {
          rows.add(await _commandes.getCommande(id));
        } catch (_) {
          // Keep the id even if the commande fetch fails.
        }
      }
      if (!mounted) return;
      setState(() {
        _ticketIds = ids;
        _orders = rows;
        _loading = false;
      });
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _typeLabel(AppStrings s, String type) {
    switch (type) {
      case 'depot':
      case 'credit':
        return s.txDeposit;
      case 'penalite':
        return s.txPenalty;
      case 'retrait':
        return s.txWithdraw;
      case 'ajustement':
        return s.txAdjustment;
      default:
        return type;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final money = NumberFormat.currency(symbol: '', decimalDigits: 2);
    final tx = _tx;
    final ids = _ticketIds;

    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        title: Text(s.transactionDetail),
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
      ),
      body: tx == null
          ? Center(child: Text(s.transactionNotFound))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: WebSurfaces.card(radius: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _typeLabel(s, tx.type),
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 0.4,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${money.format(tx.montant)} DT',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormat('dd/MM/yyyy HH:mm')
                            .format(tx.date.toLocal()),
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s.relatedColis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.espresso,
                  ),
                ),
                Text(
                  s.relatedColisCount(ids.length),
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                const SizedBox(height: 8),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (ids.isEmpty)
                  EmptyState(
                    message: s.noRelatedColis,
                    icon: Icons.inventory_2_outlined,
                  )
                else if (_orders.isEmpty)
                  ...ids.map(
                    (id) => ListTile(
                      title: Text('HT$id'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OrderDetailsScreen(orderId: id),
                          ),
                        );
                      },
                    ),
                  )
                else
                  ..._orders.map((order) {
                    return Card(
                      child: ListTile(
                        title: Text(
                          order.displayId,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          [
                            if (order.produitNom.isNotEmpty) order.produitNom,
                            if (order.clientNom.isNotEmpty) order.clientNom,
                          ].join(' · '),
                        ),
                        trailing: Text(
                          '${money.format(orderNetCredit(order))} DT',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  OrderDetailsScreen(orderId: order.id),
                            ),
                          );
                        },
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}
