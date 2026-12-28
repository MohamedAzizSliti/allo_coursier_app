import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../l10n/l10n.dart';
import '../models/commande_model.dart';
import '../theme/app_theme.dart';
import 'client_phone_links.dart';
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

  static final _dateFmt = DateFormat('dd/MM/yyyy');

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
    final created = commande.dateTime != null
        ? _dateFmt.format(commande.dateTime!.toLocal())
        : s.na;
    final delivery = commande.deliveryDateTime != null
        ? _dateFmt.format(commande.deliveryDateTime!)
        : null;
    final selecting = onSelectedChanged != null;
    final client = commande.clientNom.trim();
    final product = commande.produitNom.trim();
    final ville = commande.clientVille.trim().isNotEmpty
        ? commande.clientVille.trim()
        : commande.clientGouvernorat.trim();
    final phone = commande.clientTelephone.trim();

    final base = WebSurfaces.card();
    return Container(
      key: Key('order-card-${commande.id}'),
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: selected
          ? base.copyWith(
              color: AppColors.brand.withValues(alpha: 0.07),
              border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
            )
          : base,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: selecting
              ? () => onSelectedChanged!(!selected)
              : onView,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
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
                        product.isEmpty
                            ? s.orderTitle(commande.displayId)
                            : '${s.orderTitle(commande.displayId)}  $product',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.espresso,
                        ),
                      ),
                      if (client.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          client,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                      if (ville.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          ville,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMedium,
                          ),
                        ),
                      ],
                      if (phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        ClientPhoneLinks(phones: phone, enabled: !selecting),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        delivery == null
                            ? s.dateLabel(created)
                            : '${s.deliveryDate} : $delivery',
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
                          if (commande.produitFragile)
                            StatusChip(
                              status: s.fragile,
                              colorOverride: AppColors.warning,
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
          ),
        ),
      ),
    );
  }
}
