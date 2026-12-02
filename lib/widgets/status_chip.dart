import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

class StatusChip extends StatelessWidget {
  final String status;
  final Color? colorOverride;

  const StatusChip({
    super.key,
    required this.status,
    this.colorOverride,
  });

  @override
  Widget build(BuildContext context) {
    final color = colorOverride ?? AppTheme.getStatusColor(status);
    final label = colorOverride != null
        ? status
        : statusLabel(status, context.s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
