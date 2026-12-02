import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../models/commande_model.dart';
import '../theme/app_theme.dart';
import 'parcel_amounts_card.dart';
import 'status_chip.dart';

class OrderListCard extends StatelessWidget {
  const OrderListCard({
    super.key,
    required this.commande,
    required this.onView,
    this.onPrint,
    this.showDeliveryFee = true,
    this.selected = false,
    this.onSelectedChanged,
  });

  static final _dateFmt = DateFormat('dd/MM/yyyy HH:mm');

  final CommandeModel commande;
  final VoidCallback onView;
  final VoidCallback? onPrint;

  /// Expéditeur money view: prix colis only (no frais de livraison).
  final bool showDeliveryFee;

  /// Multi-select for batch PDF print.
  final bool selected;
  final ValueChanged<bool>? onSelectedChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final dateStr = commande.dateTime != null
        ? _dateFmt.format(commande.dateTime!)
        : s.na;
    final selecting = onSelectedChanged != null;
    final client = commande.clientNom.trim();

    final base = WebSurfaces.card();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: selected
          ? base.copyWith(
              color: AppColors.brand.withValues(alpha: 0.07),
              border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
            )
          : base,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (selecting) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Checkbox(
                value: selected,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => onSelectedChanged!(v ?? false),
              ),
            ),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.orderTitle(commande.displayId),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.espresso,
                  ),
                ),
                if (client.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    s.clientName(client),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMedium,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  s.dateLabel(dateStr),
                  style: const TextStyle(
                    color: AppColors.textMedium,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                ParcelAmountLines(
                  colisPrice: commande.produitPrixTotal,
                  deliveryFee: commande.fraisLivraison,
                  dense: true,
                  showDeliveryFee: showDeliveryFee,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusChip(status: commande.status),
                    StatusChip(
                      status: commande.paid ? s.paid : s.unpaid,
                      colorOverride: commande.paid
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: s.view,
                visualDensity: VisualDensity.compact,
                onPressed: onView,
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 22,
                  color: AppColors.updateBlue,
                ),
              ),
              if (onPrint != null)
                IconButton(
                  tooltip: s.print,
                  visualDensity: VisualDensity.compact,
                  onPressed: onPrint,
                  icon: const Icon(
                    Icons.print_outlined,
                    size: 22,
                    color: AppColors.brand,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
