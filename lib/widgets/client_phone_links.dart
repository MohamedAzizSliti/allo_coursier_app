import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/client_phones.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

class ClientPhoneLinks extends StatelessWidget {
  const ClientPhoneLinks({
    super.key,
    required this.phones,
    this.onCall,
    this.style,
    this.enabled = true,
  });

  final String phones;
  final ValueChanged<String>? onCall;
  final TextStyle? style;
  final bool enabled;

  Future<void> _call(BuildContext context, String phone) async {
    if (!enabled) return;
    if (onCall != null) {
      onCall!(phone);
      return;
    }
    final digits = dialableClientPhone(phone);
    if (digits.isEmpty) {
      _showCallError(context);
      return;
    }
    try {
      final url = Uri(scheme: 'tel', path: digits);
      final launched = await canLaunchUrl(url) && await launchUrl(url);
      if (!launched && context.mounted) _showCallError(context);
    } catch (_) {
      if (context.mounted) _showCallError(context);
    }
  }

  void _showCallError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.s.cannotCall)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final numbers = splitClientPhones(phones);
    if (numbers.isEmpty) return const SizedBox.shrink();
    final textStyle = style ??
        const TextStyle(
          fontSize: 13,
          color: AppColors.updateBlue,
          decoration: TextDecoration.underline,
        );
    return Wrap(
      spacing: 4,
      runSpacing: 2,
      children: [
        for (final number in numbers)
          TextButton(
            onPressed: enabled ? () => _call(context, number) : null,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Text(
              number,
              textDirection: TextDirection.ltr,
              style: textStyle,
            ),
          ),
      ],
    );
  }
}
