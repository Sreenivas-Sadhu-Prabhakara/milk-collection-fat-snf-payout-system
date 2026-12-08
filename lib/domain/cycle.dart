/// Payout cycles: the short settlement periods a collection centre pays its
/// members on.
library;

import 'dates.dart';

enum CycleScheme {
  /// Monday to Sunday.
  weekly('Weekly (Mon–Sun)'),

  /// 1–10, 11–20, 21–end of month: the common "ten-day bill".
  tenDay('10-day (1–10, 11–20, 21–end)'),

  /// 1–15, 16–end of month.
  fifteenDay('Fortnightly (1–15, 16–end)');

  const CycleScheme(this.label);
  final String label;

  static CycleScheme fromName(String? name) => CycleScheme.values.firstWhere(
    (s) => s.name == name,
    orElse: () => tenDay,
  );
}

/// One payout period, both ends inclusive.
class Cycle {
  const Cycle(this.scheme, this.start, this.end);

  final CycleScheme scheme;
  final DateTime start;
  final DateTime end;

  /// Stable identifier: the scheme and the first day.
  String get key => '${scheme.name}:${isoDay(start)}';

  bool contains(DateTime day) => !day.isBefore(start) && !day.isAfter(end);

  int get days => end.difference(start).inDays + 1;

  Cycle get next => cycleFor(addDays(end, 1), scheme);

  Cycle get previous => cycleFor(addDays(start, -1), scheme);

  String get label => '${dayLabel(start)} – ${dayLabel(end)}';

  @override
  bool operator ==(Object other) =>
      other is Cycle &&
      other.scheme == scheme &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(scheme, start, end);
}

/// The cycle of [scheme] that contains [day].
Cycle cycleFor(DateTime day, CycleScheme scheme) {
  final d = dayOf(day);
  switch (scheme) {
    case CycleScheme.weekly:
      final start = addDays(d, -(d.weekday - DateTime.monday));
      return Cycle(scheme, start, addDays(start, 6));
    case CycleScheme.tenDay:
      if (d.day <= 10) {
        return Cycle(
          scheme,
          DateTime.utc(d.year, d.month, 1),
          DateTime.utc(d.year, d.month, 10),
        );
      }
      if (d.day <= 20) {
        return Cycle(
          scheme,
          DateTime.utc(d.year, d.month, 11),
          DateTime.utc(d.year, d.month, 20),
        );
      }
      return Cycle(scheme, DateTime.utc(d.year, d.month, 21), monthEnd(d));
    case CycleScheme.fifteenDay:
      if (d.day <= 15) {
        return Cycle(
          scheme,
          DateTime.utc(d.year, d.month, 1),
          DateTime.utc(d.year, d.month, 15),
        );
      }
      return Cycle(scheme, DateTime.utc(d.year, d.month, 16), monthEnd(d));
  }
}
