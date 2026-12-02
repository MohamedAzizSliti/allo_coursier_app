import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/colis_payout.dart';
import '../../domain/handover.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../models/vehicle_model.dart';
import '../../services/commande_api_service.dart';
import '../../services/payment_api_service.dart';
import '../../services/vehicle_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/vehicle_dropdown.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final CommandeApiService _commandeService = CommandeApiService();
  final VehicleApiService _vehicleService = VehicleApiService();
  final PaymentApiService _paymentService = PaymentApiService();
  final TextEditingController _amountController = TextEditingController();

  String? selectedVehicleId;
  num totalCollected = 0;
  num totalDeliveryFees = 0;
  num cancellationFees = 0;
  num remainingNet = 0;
  List<CommandeModel> filteredOrders = [];
  DateTime selectedDate = DateTime.now();

  List<VehicleModel> _vehicles = [];
  String? _error;
  bool _loadingVehicles = true;
  bool _loadingOrders = false;
  bool _confirming = false;
  int _ordersRequest = 0;

  @override
  void initState() {
    super.initState();
    _fetchVehicles();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _fetchVehicles() async {
    if (!_loadingVehicles && mounted) {
      setState(() => _loadingVehicles = true);
    }
    try {
      final vehicles = await _vehicleService.listVehicles();
      if (!mounted) return;
      setState(() {
        _vehicles = vehicles;
        _error = null;
        _loadingVehicles = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = context.s.cannotLoadVehicles;
          _loadingVehicles = false;
        });
      }
    }
  }

  Future<void> _fetchOrders() async {
    if (selectedVehicleId == null) return;
    final request = ++_ordersRequest;
    setState(() {
      _loadingOrders = true;
      _error = null;
    });

    try {
      final day =
          DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      final page = await _commandeService.listCommandesPage(
        pageSize: CommandeApiService.maxPageSize,
        vehicleId: selectedVehicleId,
        deliveryFrom: DateFormat('yyyy-MM-dd').format(day),
        deliveryTo: DateFormat('yyyy-MM-dd')
            .format(day.add(const Duration(days: 1))),
      );
      if (!mounted || request != _ordersRequest) return;

      final matching = page.rows.where((order) {
        final id = order.vehicleId?.trim();
        return id == null || id.isEmpty || id == selectedVehicleId;
      }).toList();
      final totals = paymentTotals(matching);

      setState(() {
        filteredOrders = matching;
        totalCollected = totals.totalCollected;
        totalDeliveryFees = totals.totalDeliveryFees;
        cancellationFees = totals.cancellationFees;
        remainingNet = montantResteTotal(matching);
        _error = null;
        _loadingOrders = false;
      });
    } catch (e) {
      if (mounted && request == _ordersRequest) {
        setState(() {
          _error = context.s.cannotLoadOrders;
          _loadingOrders = false;
        });
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != selectedDate) {
      setState(() => selectedDate = picked);
      _fetchOrders();
    }
  }

  Future<void> _confirmPayment() async {
    if (filteredOrders.isEmpty) return;

    final orderIds = paymentOrderIds(filteredOrders);
    if (orderIds.isEmpty) return;

    final rawAmount = _amountController.text.trim().replaceAll(',', '.');
    double? amount;
    if (rawAmount.isNotEmpty) {
      amount = double.tryParse(rawAmount);
      if (amount == null || amount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.s.paymentError)),
        );
        return;
      }
    }

    setState(() => _confirming = true);
    try {
      final result = await _paymentService.confirmPayments(
        orderIds,
        amount: amount,
      );
      if (!mounted) return;

      _amountController.clear();
      _fetchOrders();

      final credits =
          result['credits'] is List ? (result['credits'] as List).length : 0;
      final penalties = result['penalties'] is List
          ? (result['penalties'] as List).length
          : 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.paymentConfirmed(credits, penalties))),
      );

      setState(() {
        totalCollected = 0;
        totalDeliveryFees = 0;
        cancellationFees = 0;
        remainingNet = 0;
      });
    } catch (e) {
      debugPrint('Error confirming payment: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is Exception ? e.toString() : context.s.paymentError,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final dayLabel = DateFormat('yyyy-MM-dd').format(selectedDate);

    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(title: Text(s.payments)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ErrorBanner(
                      message: _error!,
                      onRetry: selectedVehicleId == null
                          ? _fetchVehicles
                          : _fetchOrders,
                    ),
                  ),
                if (_loadingVehicles)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  VehicleDropdown(
                    vehicles: _vehicles,
                    value: selectedVehicleId,
                    hint: s.selectVehicle,
                    onChanged: (value) {
                      setState(() => selectedVehicleId = value);
                      _fetchOrders();
                    },
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _selectDate(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.espresso,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.event_outlined, color: AppColors.brand),
                  label: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      dayLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: WebSurfaces.card(radius: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.collectedTotal(totalCollected.toStringAsFixed(2)),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.deliveryFeesLine(
                          totalDeliveryFees.toStringAsFixed(2),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.cancellationFeesLine(
                          cancellationFees.toStringAsFixed(2),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.warning,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1, color: AppColors.border),
                      ),
                      Text(
                        '${s.remainingAmountLabel} : ${s.amountTnd(remainingNet.toStringAsFixed(2))}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: s.payoutAmountHint,
                    prefixIcon: const Icon(Icons.payments_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                if (_loadingOrders)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filteredOrders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                      message: s.noOrdersForSelection,
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  )
                else
                  ...filteredOrders.map((order) {
                    final reste = order.remainingPayout;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: WebSurfaces.card(radius: 14),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        title: Text(
                          s.orderTitle(order.displayId),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.espresso,
                          ),
                        ),
                        subtitle: Text(
                          order.paid
                              ? s.amountLine(
                                  orderNetCredit(order).toStringAsFixed(2),
                                )
                              : '${s.netRemainingLine} : ${s.amountTnd(reste.toStringAsFixed(2))}',
                          style: const TextStyle(
                            color: AppColors.textMedium,
                            fontSize: 13,
                          ),
                        ),
                        trailing: StatusChip(
                          status: order.paid ? s.paid : s.unpaid,
                          colorOverride: order.paid
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: !_loadingOrders &&
                          !_confirming &&
                          filteredOrders.isNotEmpty
                      ? _confirmPayment
                      : null,
                  child: _confirming
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          s.confirmPayment,
                          style: const TextStyle(fontWeight: FontWeight.w700),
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
