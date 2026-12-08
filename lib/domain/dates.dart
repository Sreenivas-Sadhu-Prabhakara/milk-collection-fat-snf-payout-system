/// Calendar days, without times or time zones.
///
/// A collection belongs to a *day* and a *shift*, not an instant, so every
/// date in the book is a UTC midnight and stored as `YYYY-MM-DD`.
library;

/// The calendar day of [moment], as a UTC midnight.
DateTime dayOf(DateTime moment) =>
    DateTime.utc(moment.year, moment.month, moment.day);

/// `2026-12-08`
String isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Parses `YYYY-MM-DD`; `null` for anything else.
DateTime? parseIsoDay(String? text) {
  if (text == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (m == null) return null;
  final d = DateTime.utc(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
  return isoDay(d) == text ? d : null;
}

DateTime addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

/// The last day of [day]'s month.
DateTime monthEnd(DateTime day) => DateTime.utc(day.year, day.month + 1, 0);

const _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// `8 Dec 2026`
String dayLabel(DateTime day) =>
    '${day.day} ${_months[day.month - 1]} ${day.year}';

/// `Tue 8 Dec`
String shortDayLabel(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';
