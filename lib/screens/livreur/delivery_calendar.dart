import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/driver_calendar.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';

/// Month calendar with per-day delivery counts (web `DeliveryCalendar`).
class DeliveryCalendar extends StatelessWidget {
  const DeliveryCalendar({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.countsByDay,
    required this.onMonthChange,
    required this.onSelectDay,
    DateTime? today,
  }) : today = today;

  final DateTime month;
  final DateTime selectedDay;
  final Map<String, int> countsByDay;
  final ValueChanged<DateTime> onMonthChange;
  final ValueChanged<DateTime> onSelectDay;
  final DateTime? today;

  static const _weekdays = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final now = today ?? DateTime.now();
    final days = monthCalendarDays(month);
    final locale = Localizations.localeOf(context).toString();
    final monthLabel = DateFormat('MMMM yyyy', locale).format(month);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: WebSurfaces.card(radius: 20),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: s.previousMonth,
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChange(
                  DateTime(month.year, month.month - 1, 1),
                ),
                icon: const Icon(Icons.chevron_left),
                color: AppColors.espresso,
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.espresso,
                  ),
                ),
              ),
              IconButton(
                tooltip: s.nextMonth,
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChange(
                  DateTime(month.year, month.month + 1, 1),
                ),
                icon: const Icon(Icons.chevron_right),
                color: AppColors.espresso,
              ),
            ],
          ),
          Row(
            children: [
              for (final label in _weekdays)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMedium,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: days.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              final day = days[index];
              final key = dayKey(day);
              final count = countsByDay[key] ?? 0;
              final inMonth = day.month == month.month;
              final selected = dayKey(day) == dayKey(selectedDay);
              final isToday = dayKey(day) == dayKey(now);

              return Material(
                color: selected ? AppColors.espresso : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelectDay(day),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: !selected && isToday
                          ? Border.all(
                              color: AppColors.espresso.withValues(alpha: 0.4),
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 14,
                            color: selected
                                ? Colors.white
                                : (inMonth
                                    ? AppColors.espresso
                                    : AppColors.textLight),
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.2)
                                  : AppColors.brand.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? Colors.white
                                    : AppColors.brand,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
