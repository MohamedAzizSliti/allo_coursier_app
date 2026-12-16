import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';

import '../../domain/dates.dart';
import '../../domain/gouvernorat_groups.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../models/user_model.dart';
import '../../models/vehicle_model.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/circuit_api_service.dart';
import '../../services/commande_api_service.dart';
import '../../services/staff_delivery_prefs.dart';
import '../../services/vehicle_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/parcel_amounts_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/vehicle_dropdown.dart';
import 'GenerateDeliveryPDF.dart';
import 'commande_details_screen.dart';

class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  final CommandeApiService _commandeService = CommandeApiService();
  final VehicleApiService _vehicleService = VehicleApiService();
  final CircuitApiService _circuitService = CircuitApiService();
  final UserApiService _userService = UserApiService();

  String? selectedCarId;
  List<CommandeModel> activeDeliveries = [];
  /// Calendar day only — same as web delivery-circuit (date required).
  DateTime? selectedDate;
  final TextEditingController _searchController = TextEditingController();
  bool isLoading = false;
  bool _generating = false;
  String? _error;

  List<VehicleModel> _vehicles = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    selectedDate = DateTime(now.year, now.month, now.day);
    _restorePrefsThenLoad();
  }

  Future<void> _restorePrefsThenLoad() async {
    try {
      final prefs = await StaffDeliveryPrefsService.instance.read();
      if (!mounted) return;
      if (prefs.dateValue.isNotEmpty) {
        final parts = prefs.dateValue.split('-');
        if (parts.length == 3) {
          final year = int.tryParse(parts[0]);
          final month = int.tryParse(parts[1]);
          final day = int.tryParse(parts[2]);
          if (year != null && month != null && day != null) {
            selectedDate = DateTime(year, month, day);
          }
        }
      }
      if (prefs.vehicleId.isNotEmpty) {
        selectedCarId = prefs.vehicleId;
      }
    } catch (_) {
      // Keep today's default date if prefs are corrupt.
    }
    if (!mounted) return;
    await _fetchVehicles();
    if (selectedCarId != null) await _fetchActiveDeliveries();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchVehicles() async {
    try {
      final vehicles = await _vehicleService.listVehicles();
      if (!mounted) return;
      final stillValid = selectedCarId != null &&
          vehicles.any((v) => v.id == selectedCarId);
      setState(() {
        _vehicles = vehicles;
        if (!stillValid) selectedCarId = null;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = context.s.cannotLoadVehicles);
    }
  }

  Future<void> _fetchActiveDeliveries() async {
    if (selectedCarId == null) {
      setState(() {
        activeDeliveries = [];
        isLoading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      isLoading = true;
      activeDeliveries = [];
      _error = null;
    });

    try {
      // Same query as web delivery-circuit: vehicle + calendar dayRange.
      final range = dayRange(selectedDate ?? DateTime.now());
      final page = await _commandeService.listCommandesPage(
        pageSize: CommandeApiService.maxPageSize,
        vehicleId: selectedCarId,
        deliveryFrom: range.deliveryFrom,
        deliveryTo: range.deliveryTo,
      );
      if (!mounted) return;

      setState(() {
        activeDeliveries = page.rows;
        isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          activeDeliveries = [];
          isLoading = false;
          _error = context.s.cannotLoadDeliveries;
        });
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => selectedDate = picked);
      await StaffDeliveryPrefsService.instance.write(
        dateValue: DateFormat('yyyy-MM-dd').format(picked),
      );
      _fetchActiveDeliveries();
    }
  }

  Map<String, Map<String, List<CommandeModel>>> _categorizeDeliveries() {
    final unknown = context.s.unknown;
    final Map<String, Map<String, List<CommandeModel>>> categorizedData = {};
    for (final group in groupOrdersByGouvernorat(
      activeDeliveries,
      unknownLabel: unknown,
    )) {
      for (final order in group.orders) {
        categorizedData.putIfAbsent(group.gouvernorat, () => {});
        categorizedData[group.gouvernorat]!
            .putIfAbsent(order.status, () => [])
            .add(order);
      }
    }
    return categorizedData;
  }

  Future<void> _generateCircuit() async {
    if (_generating) return;
    if (selectedCarId == null) {
      Fluttertoast.showToast(
        msg: context.s.noVehicleSelected,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }
    if (selectedDate == null) {
      Fluttertoast.showToast(
        msg: context.s.chooseDate,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    final matched = _vehicles.where((v) => v.id == selectedCarId);
    final vehicle = matched.isEmpty ? null : matched.first;
    if (vehicle == null) {
      Fluttertoast.showToast(
        msg: context.s.noVehicleSelected,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    final livreurId = vehicle.livreur?.trim();
    if (livreurId == null || livreurId.isEmpty) {
      Fluttertoast.showToast(
        msg: context.s.noDriverAssigned,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    setState(() => _generating = true);
    try {
      final day = selectedDate!;
      final dayKey = DateFormat('yyyy-MM-dd').format(day);
      final bonFuture = _circuitService.bonLivraison(
        vehicleId: vehicle.id,
        day: dayKey,
      );

      String livreurName = context.s.unknown;
      try {
        final UserModel livreur = await _userService.getUser(livreurId);
        final name = livreur.name.trim();
        if (name.isNotEmpty) livreurName = name;
      } catch (_) {
        // Sheet still useful without the driver profile.
      }

      final bon = await bonFuture;
      if (!mounted) return;

      await printAndShowPDF(
        orders: activeDeliveries,
        livreurName: livreurName,
        vehicleLabel: vehicle.displayName,
        date: day,
        bonLivraison: bon,
      );
    } catch (e) {
      if (!mounted) return;
      final detail = e is AlloException ? e.message : context.s.cannotGenerateCircuit;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(detail)),
      );
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deliveriesByGovernorate = _categorizeDeliveries();
    final totalCommandes = activeDeliveries.length;
    final s = context.s;

    return Scaffold(
      backgroundColor: AppColors.beige,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null)
              ErrorBanner(message: _error!, onRetry: _fetchVehicles),
            Text(
              s.selectCar,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.espresso,
              ),
            ),
            const SizedBox(height: 8),
            VehicleDropdown(
              vehicles: _vehicles,
              value: selectedCarId,
              hint: s.selectVehicle,
              onChanged: (value) {
                setState(() => selectedCarId = value);
                StaffDeliveryPrefsService.instance.write(
                  vehicleId: value ?? '',
                );
                _fetchActiveDeliveries();
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: _generating ? null : () => _selectDate(context),
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    selectedDate == null
                        ? s.chooseDate
                        : DateFormat('yyyy-MM-dd').format(selectedDate!),
                  ),
                ),
                const Spacer(),
                Text(
                  s.totalOrders(totalCommandes),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.espresso,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            isLoading
                ? const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Expanded(
                    child: deliveriesByGovernorate.isEmpty
                        ? EmptyState(message: s.noDeliveries)
                        : ListView(
                            padding: const EdgeInsets.only(bottom: 12),
                            children: [
                              for (final entry
                                  in deliveriesByGovernorate.entries)
                                _GovernorateCircuitCard(
                                  governorate: entry.key,
                                  statuses: entry.value,
                                ),
                            ],
                          ),
                  ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 72, 12),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: !isLoading &&
                      _error == null &&
                      selectedCarId != null &&
                      activeDeliveries.isNotEmpty &&
                      !_generating
                  ? _generateCircuit
                  : null,
              child: _generating
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      s.generateCircuit,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GovernorateCircuitCard extends StatelessWidget {
  const _GovernorateCircuitCard({
    required this.governorate,
    required this.statuses,
  });

  final String governorate;
  final Map<String, List<CommandeModel>> statuses;

  @override
  Widget build(BuildContext context) {
    final total = statuses.values.fold(0, (sum, list) => sum + list.length);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: WebSurfaces.card(radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  governorate,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.espresso,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$total',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          children: [
            for (final statusEntry in statuses.entries)
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  title: Row(
                    children: [
                      StatusChip(status: statusEntry.key),
                      const SizedBox(width: 8),
                      Text(
                        '(${statusEntry.value.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                  children: [
                    for (final order in statusEntry.value)
                      ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        title: Text(
                          context.s.orderTitle(order.displayId),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.espresso,
                          ),
                        ),
                        isThreeLine: true,
                        subtitle: ParcelAmountLines(
                          colisPrice: order.produitPrixTotal,
                          deliveryFee: order.fraisLivraison,
                          dense: true,
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.brand,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CommandeDetailsScreen(
                                commandeId: order.id,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
