import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class FilterChipBar extends StatelessWidget {
  const FilterChipBar({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<String> values;
  final String selected;
  final String Function(String value) labelOf;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 4),
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = values[index];
          final active = value == selected;
          return FilterChip(
            label: Text(labelOf(value)),
            selected: active,
            showCheckmark: false,
            selectedColor: AppColors.brand,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: active ? Colors.white : AppColors.espresso,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            side: BorderSide(
              color: active ? AppColors.brand : AppColors.border,
              width: active ? 0 : 1,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
            onSelected: (_) => onSelected(value),
          );
        },
      ),
    );
  }
}
