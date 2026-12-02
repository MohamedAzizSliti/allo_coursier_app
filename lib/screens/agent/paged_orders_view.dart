import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../models/parcel_status.dart';
import '../../services/api_client.dart';
import '../../services/commande_api_service.dart';
import '../../services/pdf_preview.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/filter_chip_bar.dart';
import '../../widgets/order_list_card.dart';
import '../../widgets/paged_scroll.dart';
import 'commande_details_screen.dart';

class PagedOrdersView extends StatefulWidget {
  const PagedOrdersView({
    super.key,
    this.initialShipment = 'Tous',
    this.todayOnly = false,
  });

  final String initialShipment;
  final bool todayOnly;

  @override
  State<PagedOrdersView> createState() => _PagedOrdersViewState();
}

class _PagedOrdersViewState extends State<PagedOrdersView> {
  final CommandeApiService _commandeService = CommandeApiService();
  final _searchController = TextEditingController();
  final _scroll = ScrollController();

  List<CommandeModel> _rows = [];
  int _total = 0;
  int _page = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _fetchInFlight = false;
  int _fetchGen = 0;
  bool _selecting = false;
  bool _printing = false;
  final Set<String> _selected = {};
  String? _error;
  late String _shipment = widget.initialShipment;

  /// Agenda day for delivery_date. Null = all days.
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
    _scroll.addListener(_onScroll);
    _fetch(reset: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday =>
      _day != null &&
      _day!.year == _today.year &&
      _day!.month == _today.month &&
      _day!.day == _today.day;

  void _onScroll() {
    if (_fetchInFlight || _loadingMore || _loading) return;
    if (_rows.length >= _total) return;
    if (shouldLoadMoreOnScroll(_scroll)) {
      _fetch();
    }
  }

  void _prefetchIfViewportNotFilled() {
    scheduleFillViewportPrefetch(
      scroll: _scroll,
      canPrefetch: () =>
          mounted &&
          !_fetchInFlight &&
          !_loading &&
          !_loadingMore &&
          _rows.length < _total,
      loadMore: _fetch,
    );
  }

  String? _isoDay(DateTime? d) =>
      d == null ? null : DateFormat('yyyy-MM-dd').format(d);

  void _setDay(DateTime? day) {
    setState(() {
      _day = day == null
          ? null
          : DateTime(day.year, day.month, day.day);
    });
    _fetch(reset: true);
  }

  void _shiftDay(int delta) {
    final base = _day ?? _today;
    _setDay(base.add(Duration(days: delta)));
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? _today,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    _setDay(picked);
  }

  void _toggleSelecting() {
    setState(() {
      _selecting = !_selecting;
      if (!_selecting) _selected.clear();
    });
  }

  void _selectAllLoaded() {
    setState(() {
      _selected
        ..clear()
        ..addAll(_rows.map((r) => r.id));
    });
  }

  Future<void> _printSelected() async {
    if (_printing) return;
    final orders = _rows.where((r) => _selected.contains(r.id)).toList();
    if (orders.isEmpty) {
      setState(() => _selected.clear());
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

  Future<void> _printOne(CommandeModel commande) async {
    final ok = await showPdfPreview(commande);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.cannotPrintOrders)),
      );
    }
  }

  Future<void> _fetch({bool reset = false}) async {
    if (_fetchInFlight && !reset) return;
    final gen = ++_fetchGen;
    _fetchInFlight = true;
    if (reset) {
      setState(() {
        _page = 0;
        _error = null;
        _loading = _rows.isEmpty;
        _refreshing = _rows.isNotEmpty;
        _selected.clear();
      });
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      final page = await _commandeService.listCommandesPage(
        page: reset ? 0 : _page,
        pageSize: CommandeApiService.maxPageSize,
        shipment: _shipment,
        search: _searchController.text,
        deliveryFrom: _isoDay(_day),
        deliveryTo: _day == null
            ? null
            : _isoDay(_day!.add(const Duration(days: 1))),
      );
      if (!mounted || gen != _fetchGen) return;
      setState(() {
        if (reset) {
          _rows = page.rows;
          _page = 1;
        } else {
          _rows = [..._rows, ...page.rows];
          _page += 1;
        }
        _total = page.total;
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        _error = null;
      });
      _prefetchIfViewportNotFilled();
    } catch (e) {
      if (!mounted || gen != _fetchGen) return;
      final message = e is AlloException ? e.message : context.s.cannotLoadOrders;
      // Keep already-loaded rows — a failed page-2 / prefetch must not blank Colis.
      if (!reset && _rows.isNotEmpty) {
        setState(() {
          _loading = false;
          _loadingMore = false;
          _refreshing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        return;
      }
      setState(() {
        _loading = false;
        _loadingMore = false;
        _refreshing = false;
        _error = message;
      });
    } finally {
      if (gen == _fetchGen) _fetchInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final dayFmt = DateFormat('EEE d MMM', Localizations.localeOf(context).toString());
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              labelText: s.searchOrdersHint,
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (_) => _fetch(reset: true),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Column(
            children: [
              Row(
                children: [
                  if (!widget.todayOnly)
                    IconButton(
                      tooltip: s.fromDate,
                      onPressed: () => _shiftDay(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.todayOnly ? null : _pickDay,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _day == null
                            ? s.agendaAllDays
                            : (_isToday
                                ? '${s.agendaToday} · ${dayFmt.format(_day!)}'
                                : dayFmt.format(_day!)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (!widget.todayOnly)
                    IconButton(
                      tooltip: s.toDate,
                      onPressed: () => _shiftDay(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                ],
              ),
              if (!widget.todayOnly)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (!_isToday)
                        TextButton(
                          onPressed: () => _setDay(_today),
                          child: Text(s.agendaToday),
                        ),
                      if (_day != null)
                        TextButton(
                          onPressed: () => _setDay(null),
                          child: Text(s.agendaAllDays),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        FilterChipBar(
          values: shipmentFilters,
          selected: _shipment,
          labelOf: (filter) => statusLabel(filter, s),
          onSelected: (value) {
            setState(() {
              _shipment = value;
              _rows = [];
              _total = 0;
            });
            _fetch(reset: true);
          },
        ),
        if (_refreshing) const LinearProgressIndicator(minHeight: 2),
        if (_total > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.orderCount(_total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    if (!_selecting)
                      TextButton.icon(
                        onPressed: _rows.isEmpty ? null : _toggleSelecting,
                        icon: const Icon(Icons.checklist_outlined, size: 18),
                        label: Text(s.selectOrders),
                      )
                    else ...[
                      TextButton(
                        onPressed: _selectAllLoaded,
                        child: Text(s.selectAllUnpaid),
                      ),
                      TextButton.icon(
                        onPressed: _toggleSelecting,
                        icon: const Icon(Icons.close, size: 18),
                        label: Text(s.clearSelection),
                      ),
                    ],
                  ],
                ),
                if (_selecting && _selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      s.selectedForPrint(_selected.length),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.brand,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null && _rows.isEmpty
                  ? ErrorBanner(
                      message: _error!,
                      onRetry: () => _fetch(reset: true),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _fetch(reset: true),
                      child: _rows.isEmpty
                          ? EmptyState(message: s.noOrders)
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.all(10),
                              itemCount: _rows.length +
                                  (_loadingMore ? 1 : 0) +
                                  (_error != null ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (_error != null && index == 0) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: ErrorBanner(
                                      message: _error!,
                                      onRetry: () => _fetch(reset: true),
                                    ),
                                  );
                                }
                                final rowIndex =
                                    _error != null ? index - 1 : index;
                                if (rowIndex >= _rows.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                final commande = _rows[rowIndex];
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
                                  onView: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CommandeDetailsScreen(
                                          commandeId: commande.id,
                                        ),
                                      ),
                                    );
                                  },
                                  onPrint: _selecting
                                      ? null
                                      : () => _printOne(commande),
                                );
                              },
                            ),
                    ),
        ),
        if (_selecting)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 72, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: !_printing && _selected.isNotEmpty
                      ? _printSelected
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
                    _selected.isEmpty
                        ? s.printSelected
                        : '${s.printSelected} (${_selected.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
