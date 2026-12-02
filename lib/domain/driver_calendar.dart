import '../models/commande_model.dart';

/// `yyyy-MM-dd` key for a delivery_date (matches web `deliveryDayKey` slice).
String deliveryDayKey(String? deliveryDate) {
  if (deliveryDate == null || deliveryDate.isEmpty) return '';
  return deliveryDate.length >= 10 ? deliveryDate.substring(0, 10) : deliveryDate;
}

String dayKey(DateTime day) {
  final local = day.toLocal();
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

bool isDeliveryOnDay(CommandeModel order, DateTime day) {
  final key = deliveryDayKey(order.deliveryDate);
  if (key.isEmpty) return false;
  return key == dayKey(day);
}

/// Counts assigned deliveries per calendar day.
Map<String, int> countDeliveriesByDay(Iterable<CommandeModel> orders) {
  final out = <String, int>{};
  for (final order in orders) {
    final key = deliveryDayKey(order.deliveryDate);
    if (key.isEmpty) continue;
    out[key] = (out[key] ?? 0) + 1;
  }
  return out;
}

/// Monday-start month grid (includes leading/trailing adjacent-month days).
List<DateTime> monthCalendarDays(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final startOffset = (first.weekday - DateTime.monday) % 7;
  final start = first.subtract(Duration(days: startOffset));
  final last = DateTime(month.year, month.month + 1, 0);
  final endOffset = (DateTime.sunday - last.weekday) % 7;
  final end = last.add(Duration(days: endOffset));
  final days = <DateTime>[];
  for (var d = start;
      !d.isAfter(end);
      d = d.add(const Duration(days: 1))) {
    days.add(DateTime(d.year, d.month, d.day));
  }
  return days;
}

/// Inclusive grid window as API bounds `[from, to)` (to = day after last cell).
({DateTime from, DateTime toExclusive}) monthDeliveryRange(DateTime month) {
  final days = monthCalendarDays(month);
  final from = days.first;
  final last = days.last;
  return (
    from: from,
    toExclusive: DateTime(last.year, last.month, last.day + 1),
  );
}
