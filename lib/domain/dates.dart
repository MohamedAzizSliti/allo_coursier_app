// Calendar-day helpers matching web `src/lib/dates.ts`.

String _yyyyMmDd(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// `[calendar day, next calendar day)` for `dateLivraison` filters.
///
/// Uses `yyyy-MM-dd` at UTC midnight so the API `dateOnly()` keeps the picked
/// calendar day. Converting local midnight with `toUtc()` shifts the day
/// behind UTC (e.g. Tunisia) and loads the wrong colis.
({String deliveryFrom, String deliveryTo}) dayRange(DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  final end = DateTime(start.year, start.month, start.day + 1);
  return (
    deliveryFrom: '${_yyyyMmDd(start)}T00:00:00.000Z',
    deliveryTo: '${_yyyyMmDd(end)}T00:00:00.000Z',
  );
}
