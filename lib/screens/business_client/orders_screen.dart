import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/monthly_invoice.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../models/parcel_status.dart';
import '../../services/api_client.dart';
import '../../services/commande_api_service.dart';
import '../../services/session_controller.dart';
import '../../services/pdf_preview.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/filter_chip_bar.dart';
import '../../widgets/order_list_card.dart';
import '../../widgets/paged_scroll.dart';
import 'order_details_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.commandeService, this.userId});

  final CommandeApiService? commandeService;
  final String? userId;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late final CommandeApiService _commandeService =
      widget.commandeService ?? CommandeApiService();
  final _searchController = TextEditingController();
  final _scroll = ScrollController();
  Timer? _searchDebounce;

  List<CommandeModel> _commandes = [];
  int _total = 0;
  double? _sum;
  int _page = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _selecting = false;
  bool _printing = false;
  final Set<String> _selected = {};
  String? _error;
  String _selectedStatus = 'Tous';
  DateTime? _from;
  DateTime? _to;
  int _fetchGen = 0;

  final List<String> _statusList = [
    'Tous',
    'En cours',
    'En dépôt',
    'En route',
    'Livrer',
    'Relivrer',
    'Retour',
    'Annuler',
    'Payé',
    'Non payé',
  ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _fetch(reset: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingMore || _loading) return;
    if (_commandes.length >= _total) return;
    if (shouldLoadMoreOnScroll(_scroll)) {
      _fetch();
    }
  }

  List<CommandeModel> get _filtered {
    return _commandes.where((c) {
      if (_from != null || _to != null) {
        final raw = c.deliveryDate ?? c.date;
        final parsed = raw == null ? null : DateTime.tryParse(raw);
        if (parsed == null) return false;
        final local = parsed.toLocal();
        if (_from != null && local.isBefore(_from!)) return false;
        if (_to != null && !local.isBefore(_to!)) return false;
      }
      if (_selectedStatus == 'Payé') return c.paid;
      if (_selectedStatus == 'Non payé') return !c.paid;
      if (_selectedStatus == 'Tous') return true;
      return parseParcelStatus(c.status) == parseParcelStatus(_selectedStatus);
    }).toList();
  }

  Future<void> _fetch({bool reset = false}) async {
    final gen = reset ? ++_fetchGen : _fetchGen;
    if (reset) {
      _searchDebounce?.cancel();
      setState(() {
        _page = 0;
        _error = null;
        _loading = true;
        _selected.clear();
      });
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      var userId = widget.userId ?? SessionController.instance.user?.id;
      userId ??= await AlloApi.instance.getStoredUserId();
      if (userId == null || userId.isEmpty) {
        if (mounted && gen == _fetchGen) {
          setState(() {
            _loading = false;
            _loadingMore = false;
            _error = context.s.cannotLoadOrders;
          });
        }
        return;
      }
      final page = await _commandeService.listCommandesForUserPage(
        userId,
        page: reset ? 0 : _page,
        search: _searchController.text,
        shipment: _shipmentQuery,
        deliveryFrom: _from == null ? null : _ymd(_from!),
        deliveryTo: _to == null ? null : _ymd(_to!),
      );
      if (!mounted || gen != _fetchGen) return;
      setState(() {
        if (reset) {
          _commandes = page.rows;
          _page = 1;
        } else {
          _commandes = [..._commandes, ...page.rows];
          _page += 1;
        }
        _total = page.total;
        _sum = page.sum;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (!mounted || gen != _fetchGen) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = context.s.cannotLoadOrders;
      });
    } catch (_) {
      if (!mounted || gen != _fetchGen) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = context.s.cannotLoadOrders;
      });
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(
              start: _from!,
              end: _to!.subtract(const Duration(days: 1)),
            )
          : DateTimeRange(start: now.subtract(const Duration(days: 30)), end: now),
    );
    if (range == null) return;
    setState(() {
      _from = DateTime(range.start.year, range.start.month, range.start.day);
      _to = DateTime(range.end.year, range.end.month, range.end.day)
          .add(const Duration(days: 1));
      _pruneSelectionTo(_filtered);
    });
    await _fetch(reset: true);
  }

  String? get _shipmentQuery {
    if (_selectedStatus == 'Tous' || _selectedStatus == 'Non payé') return null;
    return _selectedStatus;
  }

  String _ymd(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  int get _headerTotal =>
      _selectedStatus == 'Non payé' ? _filtered.length : _total;

  double? get _headerSum {
    if (_selectedStatus != 'Non payé') return _sum;
    return _filtered.fold<double>(0, (sum, row) => sum + row.produitPrixTotal);
  }

  Future<void> _monthlyInvoice() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year, now.month, 1),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: context.s.chooseMonth,
    );
    if (picked == null || !mounted) return;
    final invoice = buildMonthlyInvoice(
      orders: _commandes,
      year: picked.year,
      month: picked.month,
    );
    await showMonthlyInvoicePdf(
      invoice: invoice,
      year: picked.year,
      month: picked.month,
      expediteurName: SessionController.instance.user?.name,
    );
  }

  void _pruneSelectionTo(List<CommandeModel> rows) {
    final visible = rows.map((r) => r.id).toSet();
    _selected.removeWhere((id) => !visible.contains(id));
  }

  List<CommandeModel> _ordersForPrint(List<CommandeModel> rows) =>
      rows.where((r) => _selected.contains(r.id)).toList();

  Future<void> _printOrder(CommandeModel commande) async {
    final ok = await showPdfPreview(commande);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.cannotPrintOrders)),
      );
    }
  }

  void _toggleSelecting() {
    setState(() {
      _selecting = !_selecting;
      if (!_selecting) {
        _selected.clear();
      } else {
        _pruneSelectionTo(_filtered);
      }
    });
  }

  void _selectAllFiltered(List<CommandeModel> rows) {
    setState(() {
      _selected
        ..clear()
        ..addAll(rows.map((r) => r.id));
    });
  }

  Future<void> _printSelected(List<CommandeModel> rows) async {
    if (_printing) return;
    final orders = _ordersForPrint(rows);
    if (orders.isEmpty) {
      setState(() => _pruneSelectionTo(rows));
      return;
    }
    setState(() => _printing = true);
    try {
      final ok = await showOrdersPdfPreview(orders);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.cannotPrintOrders)),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _viewOrderDetails(CommandeModel commande) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderDetailsScreen(orderId: commande.id),
      ),
    );
    if (mounted) await _fetch(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final rows = _filtered;
    final printable = _ordersForPrint(rows);
    final headerTotal = _headerTotal;
    final headerSum = _headerSum;
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: s.searchOrdersHint,
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      _searchDebounce?.cancel();
                      _searchDebounce = Timer(const Duration(milliseconds: 300), () {
                        if (mounted) _fetch(reset: true);
                      });
                    },
                    onSubmitted: (_) {
                      _searchDebounce?.cancel();
                      _fetch(reset: true);
                    },
                  ),
                ),
                IconButton(
                  tooltip: s.monthlyInvoice,
                  onPressed: _monthlyInvoice,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                ),
                IconButton(
                  tooltip: '${s.fromDate} / ${s.toDate}',
                  onPressed: _pickRange,
                  icon: Icon(
                    Icons.date_range,
                    color: _from != null ? Theme.of(context).colorScheme.primary : null,
                  ),
                ),
                if (_from != null || _to != null)
                  IconButton(
                    tooltip: s.cancel,
                    onPressed: () {
                      setState(() {
                        _from = null;
                        _to = null;
                        _pruneSelectionTo(_filtered);
                      });
                      _fetch(reset: true);
                    },
                    icon: const Icon(Icons.clear),
                  ),
              ],
            ),
          ),
          FilterChipBar(
            values: _statusList,
            selected: _selectedStatus,
            labelOf: (status) => statusLabel(status, s),
            onSelected: (value) {
              setState(() {
                _selectedStatus = value;
                _pruneSelectionTo(_filtered);
              });
              _fetch(reset: true);
            },
          ),
          if (_loading && _commandes.isNotEmpty)
            const LinearProgressIndicator(minHeight: 2),
          if (_error != null && _commandes.isNotEmpty)
            ErrorBanner(
              message: _error!,
              onRetry: () => _fetch(reset: true),
            ),
          if (headerTotal > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      headerSum == null
                          ? s.orderCount(headerTotal)
                          : s.orderCountWithSum(
                              headerTotal,
                              headerSum.toStringAsFixed(2),
                            ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: rows.isEmpty ? null : _toggleSelecting,
                    icon: Icon(
                      _selecting ? Icons.close : Icons.checklist_outlined,
                      size: 18,
                    ),
                    label: Text(_selecting ? s.clearSelection : s.selectOrders),
                  ),
                ],
              ),
            ),
          if (_selecting && rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
              child: Wrap(
                spacing: 4,
                runSpacing: 0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => _selectAllFiltered(rows),
                    child: Text(s.selectAllUnpaid),
                  ),
                  if (printable.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _selected.clear()),
                      child: Text(s.clearSelection),
                    ),
                  if (printable.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        s.selectedForPrint(printable.length),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: _loading && _commandes.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _commandes.isEmpty
                ? ErrorBanner(
                    message: _error!,
                    onRetry: () => _fetch(reset: true),
                  )
                : RefreshIndicator(
                    onRefresh: () => _fetch(reset: true),
                    child: rows.isEmpty
                        ? EmptyState(message: s.noOrders)
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(10),
                            itemCount: rows.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= rows.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }
                              final commande = rows[index];
                              return OrderListCard(
                                commande: commande,
                                selected: _selected.contains(commande.id),
                                onSelectedChanged: _selecting
                                    ? (v) => setState(() {
                                          if (v) {
                                            _selected.add(commande.id);
                                          } else {
                                            _selected.remove(commande.id);
                                          }
                                        })
                                    : null,
                                onView: () => _viewOrderDetails(commande),
                                onPrint: _selecting
                                    ? null
                                    : () => _printOrder(commande),
                                showDeliveryFee: false,
                              );
                            },
                          ),
                  ),
          ),
          if (_selecting)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: !_printing && printable.isNotEmpty
                        ? () => _printSelected(rows)
                        : null,
                    icon: _printing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(
                      printable.isEmpty
                          ? s.printSelected
                          : '${s.printSelected} (${printable.length})',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
