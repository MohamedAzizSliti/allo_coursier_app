import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/colis_payout.dart';
import '../../domain/driver_calendar.dart';
import '../../domain/gouvernorat_groups.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../models/user_model.dart';
import '../../services/api_client.dart';
import '../../services/auth_api_service.dart';
import '../../services/commande_api_service.dart';
import '../../services/session_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import '../../widgets/status_chip.dart';
import '../agent/commande_details_screen.dart';
import 'delivery_calendar.dart';

/// Livreur « Courses » — month calendar + day list (web `LivreurOrders`).
class DriverCoursesScreen extends StatefulWidget {
  const DriverCoursesScreen({super.key, this.active = true});

  final bool active;

  @override
  State<DriverCoursesScreen> createState() => _DriverCoursesScreenState();
}

class _DriverCoursesScreenState extends State<DriverCoursesScreen> {
  final CommandeApiService _service = CommandeApiService();

  late DateTime _month;
  late DateTime _selectedDay;
  List<CommandeModel> _monthOrders = const [];
  bool _loading = true;
  bool _noVehicle = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _month = DateTime(now.year, now.month, 1);
    _load();
  }

  @override
  void didUpdateWidget(covariant DriverCoursesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _load();
    }
  }

  Future<UserModel?> _resolveDriver() async {
    var driver = SessionController.instance.user;
    try {
      final live = await AuthApiService().getCurrentUser();
      SessionController.instance.rememberUser(live);
      return live;
    } catch (_) {
      if (driver != null && driver.id.isNotEmpty) return driver;
      final stored = await AlloApi.instance.getStoredUserId();
      if (stored == null || stored.isEmpty) return null;
      return UserModel(
        id: stored,
        email: '',
        name: '',
        role: 'delivery_person',
      );
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final driver = await _resolveDriver();
      if (driver == null) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = context.s.cannotLoadOrders;
        });
        return;
      }
      final vehicle = driver.vehicleId?.trim();
      if (vehicle == null || vehicle.isEmpty) {
        if (!mounted) return;
        setState(() {
          _monthOrders = const [];
          _noVehicle = true;
          _loading = false;
        });
        return;
      }

      final range = monthDeliveryRange(_month);
      final rows = await _service.listAssignedParcelsInRange(
        driver,
        from: range.from,
        toExclusive: range.toExclusive,
      );
      if (!mounted) return;
      setState(() {
        _monthOrders = rows;
        _noVehicle = false;
        _loading = false;
        _error = null;
      });
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.s.cannotLoadOrders;
      });
    }
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = DateTime(day.year, day.month, day.day);
      _month = DateTime(day.year, day.month, 1);
    });
  }

  void _changeMonth(DateTime month) {
    setState(() {
      _month = DateTime(month.year, month.month, 1);
      _selectedDay = _month;
    });
    _load();
  }

  List<CommandeModel> get _dayOrders => _monthOrders
      .where((o) => isDeliveryOnDay(o, _selectedDay))
      .toList();

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final counts = countDeliveriesByDay(_monthOrders);
    final dayOrders = _dayOrders;

    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.brand,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_error != null)
            ErrorBanner(message: _error!, onRetry: _load)
          else if (_noVehicle)
            EmptyState(message: s.noVehicleAssigned)
          else ...[
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            DeliveryCalendar(
              month: _month,
              selectedDay: _selectedDay,
              countsByDay: _loading ? const {} : counts,
              onMonthChange: _changeMonth,
              onSelectDay: _selectDay,
            ),
            const SizedBox(height: 16),
            if (_loading && _monthOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (dayOrders.isEmpty)
              EmptyState(message: s.noOrders)
            else
              ...groupOrdersByGouvernorat(
                dayOrders,
                unknownLabel: s.unknown,
              ).expand((group) sync* {
                yield _GouvernoratSectionHeader(
                  title: group.gouvernorat,
                  count: group.count,
                );
                for (final order in group.orders) {
                  yield _CourseRow(
                    order: order,
                    onOpen: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              CommandeDetailsScreen(commandeId: order.id),
                        ),
                      );
                    },
                  );
                }
              }),
          ],
        ],
      ),
    );
  }
}

class _GouvernoratSectionHeader extends StatelessWidget {
  const _GouvernoratSectionHeader({
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            margin: const EdgeInsetsDirectional.only(end: 8),
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.espresso,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.brand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.order, required this.onOpen});

  final CommandeModel order;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final money = NumberFormat.currency(symbol: '', decimalDigits: 2);
    final delivery = order.deliveryDateTime != null
        ? DateFormat('dd/MM/yyyy').format(order.deliveryDateTime!)
        : s.na;
    final subtitle = [
      if (order.clientNom.trim().isNotEmpty) order.clientNom.trim(),
      if (order.clientVille.trim().isNotEmpty) order.clientVille.trim(),
      delivery,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: order.displayId,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.espresso,
                              ),
                            ),
                            TextSpan(
                              text:
                                  ' · ${order.produitNom.trim().isEmpty ? s.parcels : order.produitNom.trim()}',
                              style: const TextStyle(
                                color: AppColors.textMedium,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${money.format(orderNetCredit(order))} DT',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.espresso,
                      ),
                    ),
                    const SizedBox(height: 4),
                    StatusChip(status: order.status),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
