import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/client_phones.dart';
import '../../domain/delivery_schedule.dart';
import '../../domain/expediteur_order_actions.dart';
import '../../l10n/l10n.dart';
import '../../models/commande_model.dart';
import '../../services/api_client.dart';
import '../../services/commande_api_service.dart';
import '../../services/pdf_preview.dart';
import '../../services/session_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/parcel_amounts_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/ville_picker.dart';

class OrderDetailsScreen extends StatefulWidget {
  final String orderId;
  final CommandeApiService? commandeService;

  const OrderDetailsScreen({
    required this.orderId,
    this.commandeService,
    super.key,
  });

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late final CommandeApiService _commandeService =
      widget.commandeService ?? CommandeApiService();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  CommandeModel? _commande;
  bool _isLoading = true;
  bool _editing = false;
  bool _busy = false;
  String? _error;
  PickedVille? _place;
  DateTime? _deliveryDate;

  bool get _editable {
    final order = _commande;
    if (order == null) return false;
    final userId = SessionController.instance.user?.id;
    return expediteurCanEditOrder(order, userId: userId);
  }

  bool get _canDelete {
    final order = _commande;
    if (order == null) return false;
    final userId = SessionController.instance.user?.id;
    return expediteurCanDeleteOrder(order, userId: userId);
  }

  bool get _canCancel {
    final order = _commande;
    if (order == null) return false;
    final userId = SessionController.instance.user?.id;
    return expediteurCanCancelOrder(order, userId: userId);
  }

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _hydrateEditors(CommandeModel order) {
    _phoneController.text = order.clientTelephone;
    _addressController.text = order.clientAdresse;
    _place = order.clientVille.trim().isEmpty &&
            order.clientGouvernorat.trim().isEmpty
        ? null
        : PickedVille(
            categoryId: '',
            villeId: '',
            gouvernorat: order.clientGouvernorat,
            ville: order.clientVille,
            tarif: order.fraisLivraison,
            weekdays: weekdaysFor(order.clientGouvernorat).toList(),
          );
    _deliveryDate = order.deliveryDateTime;
  }

  Future<void> _fetchDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final commande = await _commandeService.getCommande(widget.orderId);
      if (!mounted) return;
      _hydrateEditors(commande);
      setState(() {
        _commande = commande;
        _isLoading = false;
        _editing = false;
      });
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = context.s.cannotLoadOrder;
      });
    }
  }

  Future<void> _pickDeliveryDate() async {
    final place = _place;
    if (place == null) return;
    final days = weekdaysForPlace(place.weekdays, place.gouvernorat);
    final now = DateTime.now();
    final first = earliestSelectableDeliveryDay(now);
    final preferred = _deliveryDate != null &&
            isSelectableDeliveryDay(days, _deliveryDate!, now: now)
        ? dateOnlyLocal(_deliveryDate!)
        : firstSelectableDeliveryDate(days, now: now);
    final initial = preferred.isBefore(first) ? first : preferred;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: first.add(const Duration(days: 90)),
      selectableDayPredicate: (day) =>
          isSelectableDeliveryDay(days, day, now: now),
    );
    if (picked == null || !mounted) return;
    setState(() => _deliveryDate = picked);
  }

  Future<void> _saveEdits() async {
    final order = _commande;
    final place = _place;
    final s = context.s;
    if (order == null || !_editable) return;
    if (place == null ||
        place.ville.trim().isEmpty ||
        place.gouvernorat.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.villeRequired)),
      );
      return;
    }

    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();
    if (!_isValidPhone(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.phoneInvalid)));
      return;
    }
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.fillAllFields)));
      return;
    }
    final allowedDays = weekdaysForPlace(place.weekdays, place.gouvernorat);
    if (_deliveryDate == null ||
        !isSelectableDeliveryDay(allowedDays, _deliveryDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.selectDeliveryDate)),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final updated = await _commandeService.patchCommande(order.id, {
        'client_telephone': phone,
        'client_adresse': address,
        'client_ville': place.ville,
        'client_gouvernorat': place.gouvernorat,
        'delivery_date':
            '${DateFormat('yyyy-MM-dd').format(_deliveryDate!)}T00:00:00.000Z',
      });
      if (!mounted) return;
      _hydrateEditors(updated);
      setState(() {
        _commande = updated;
        _editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.orderUpdated)),
      );
    } on AlloException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.updateError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteOrder() async {
    final order = _commande;
    final s = context.s;
    if (order == null || !_canDelete) return;

    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteOrder),
        content: Text(s.deleteForever),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _commandeService.deleteCommande(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.orderDeletedSuccess)),
      );
      Navigator.pop(context, true);
    } on AlloException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.updateError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelOrder() async {
    final order = _commande;
    final s = context.s;
    if (order == null || !_canCancel) return;

    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.cancelOrderConfirmTitle),
        content: Text(s.cancelOrderConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.cancelOrderConfirm),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _commandeService.patchCommande(order.id, {
        'status': 'Annuler',
        'reason': kExpediteurCancelReason,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.orderCancelledSuccess)),
      );
      Navigator.pop(context, true);
    } on AlloException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.updateError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isValidPhone(String value) => isClientPhoneOrPair(value);

  double? _productsAmount(CommandeModel order) {
    if (order.produitList.isEmpty) return null;
    var total = 0.0;
    for (final line in order.produitList) {
      final quantity = (line['quantity'] as num?)?.toDouble() ?? 0;
      final price = (line['pricePerKilo'] as num?)?.toDouble() ?? 0;
      total += quantity * price;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        title: Text(s.orderDetails),
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        actions: [
          if (_commande != null)
            IconButton(
              tooltip: s.print,
              icon: const Icon(Icons.print_outlined),
              onPressed: _busy ? null : () => showPdfPreview(_commande!),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _fetchDetails,
                          child: Text(s.retry),
                        ),
                      ],
                    ),
                  ),
                )
              : _commande == null
                  ? Center(child: Text(s.orderNotFound))
                  : RefreshIndicator(
                      onRefresh: _fetchDetails,
                      color: AppColors.brand,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                        children: [
                          _HeaderCard(order: _commande!),
                          const SizedBox(height: 14),
                          _SectionCard(
                            title: s.client,
                            icon: Icons.person_outline,
                            child: _editing && _editable
                                ? Column(
                                    children: [
                                      TextField(
                                        controller: _phoneController,
                                        keyboardType: TextInputType.text,
                                        decoration: InputDecoration(
                                          labelText: s.phone,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TextField(
                                        controller: _addressController,
                                        decoration: InputDecoration(
                                          labelText: s.address,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      VillePicker(
                                        value: _place,
                                        onChanged: (place) {
                                          setState(() {
                                            _place = place;
                                            _deliveryDate = null;
                                          });
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          _deliveryDate == null
                                              ? s.selectDeliveryDate
                                              : '${s.deliveryDate} : ${DateFormat('yyyy-MM-dd').format(_deliveryDate!)}',
                                        ),
                                        trailing: const Icon(Icons.event),
                                        enabled: _place != null && !_busy,
                                        onTap: _pickDeliveryDate,
                                      ),
                                      Align(
                                        alignment: AlignmentDirectional.centerStart,
                                        child: TextButton.icon(
                                          onPressed: _place == null || _busy
                                              ? null
                                              : () {
                                                  final now = DateTime.now();
                                                  setState(() {
                                                    _deliveryDate = DateTime(
                                                      now.year,
                                                      now.month,
                                                      now.day,
                                                    );
                                                  });
                                                },
                                          icon: const Icon(
                                            Icons.today_outlined,
                                            size: 18,
                                          ),
                                          label: Text(s.agendaToday),
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _InfoRow(
                                        label: s.name,
                                        value: _text(_commande!.clientNom, s),
                                      ),
                                      _InfoRow(
                                        label: s.phone,
                                        value: _text(_commande!.clientTelephone, s),
                                      ),
                                      _InfoRow(
                                        label: s.address,
                                        value: _text(_commande!.clientAdresse, s),
                                      ),
                                      _InfoRow(
                                        label: s.city,
                                        value: _text(_commande!.clientVille, s),
                                      ),
                                      _InfoRow(
                                        label: s.governorate,
                                        value: _text(
                                          _commande!.clientGouvernorat,
                                          s,
                                        ),
                                        last: true,
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 14),
                          _SectionCard(
                            title: s.product,
                            icon: Icons.inventory_2_outlined,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_commande!.produitList.isEmpty)
                                  _InfoRow(
                                    label: s.name,
                                    value: _text(_commande!.produitNom, s),
                                    last: true,
                                  )
                                else
                                  ..._commande!.produitList.map((p) {
                                    final name = (p['name'] ?? '').toString();
                                    final qty = p['quantity'] ?? 0;
                                    final price = p['pricePerKilo'] ?? 0;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppColors.cream,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name.isEmpty ? s.na : name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.espresso,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              '${s.quantityKg}: $qty  ·  ${s.pricePerKg}: ${s.amountTnd('$price')}',
                                              style: const TextStyle(
                                                color: AppColors.textMedium,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _FlagChip(
                                      label: s.fragile,
                                      on: _commande!.produitFragile,
                                    ),
                                    _FlagChip(
                                      label: s.openBeforePay,
                                      on: _commande!.produitOuvrirAvantPaiement,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          ParcelAmountsCard(
                            colisPrice: _commande!.produitPrixTotal,
                            deliveryFee: _commande!.fraisLivraison,
                            productsAmount: _productsAmount(_commande!),
                          ),
                          const SizedBox(height: 14),
                          _SectionCard(
                            title: s.deliveryDate,
                            icon: Icons.event_outlined,
                            child: Column(
                              children: [
                                _InfoRow(
                                  label: s.orderDate,
                                  value: _commande!.dateTime != null
                                      ? DateFormat('dd/MM/yyyy HH:mm')
                                          .format(_commande!.dateTime!)
                                      : s.na,
                                ),
                                _InfoRow(
                                  label: s.deliveryDate,
                                  value: _commande!.deliveryDateTime != null
                                      ? DateFormat('dd/MM/yyyy')
                                          .format(_commande!.deliveryDateTime!)
                                      : s.na,
                                  last: true,
                                ),
                              ],
                            ),
                          ),
                          if (_editable) ...[
                            const SizedBox(height: 18),
                            if (_editing) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () {
                                              _hydrateEditors(_commande!);
                                              setState(() => _editing = false);
                                            },
                                      child: Text(s.cancel),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: _busy ? null : _saveEdits,
                                      child: Text(s.saveChanges),
                                    ),
                                  ),
                                ],
                              ),
                            ] else
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => setState(() => _editing = true),
                                icon: const Icon(Icons.edit_outlined),
                                label: Text(s.editOrder),
                              ),
                          ],
                          if (_canDelete) ...[
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.red.shade700,
                              ),
                              onPressed:
                                  _busy || _editing ? null : _deleteOrder,
                              icon: const Icon(Icons.delete_outline),
                              label: Text(s.deleteOrderAction),
                            ),
                          ],
                          if (_canCancel) ...[
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.red.shade700,
                              ),
                              onPressed:
                                  _busy || _editing ? null : _cancelOrder,
                              icon: const Icon(Icons.block),
                              label: Text(s.cancelOrder),
                            ),
                          ],
                        ],
                      ),
                    ),
    );
  }

  String _text(String value, AppStrings s) =>
      value.trim().isEmpty ? s.na : value.trim();
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.order});

  final CommandeModel order;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: WebSurfaces.card(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.orderTitle(order.displayId),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.espresso,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusChip(status: order.status),
              Chip(
                label: Text(order.paid ? s.paid : s.unpaid),
                backgroundColor: order.paid
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFFF7ED),
                side: BorderSide(
                  color: order.paid ? AppColors.success : AppColors.warning,
                ),
                labelStyle: TextStyle(
                  color: order.paid ? AppColors.success : AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: WebSurfaces.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.brand),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textMedium,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.espresso,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlagChip extends StatelessWidget {
  const _FlagChip({required this.label, required this.on});

  final String label;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFF7ED) : AppColors.cream,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: on ? AppColors.warning : AppColors.border,
        ),
      ),
      child: Text(
        '$label: ${on ? context.s.yes : context.s.no}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: on ? AppColors.warning : AppColors.textMedium,
        ),
      ),
    );
  }
}
