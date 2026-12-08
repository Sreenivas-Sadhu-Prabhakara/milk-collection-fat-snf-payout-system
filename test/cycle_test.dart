import 'package:flutter_test/flutter_test.dart';
import 'package:milk_collection/domain/cycle.dart';
import 'package:milk_collection/domain/dates.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

void main() {
  test('ten-day cycles: 1-10, 11-20, 21-end of month', () {
    expect(cycleFor(d(2026, 12, 1), CycleScheme.tenDay).end, d(2026, 12, 10));
    expect(cycleFor(d(2026, 12, 10), CycleScheme.tenDay).start, d(2026, 12, 1));
    expect(
      cycleFor(d(2026, 12, 11), CycleScheme.tenDay).start,
      d(2026, 12, 11),
    );
    expect(cycleFor(d(2026, 12, 20), CycleScheme.tenDay).end, d(2026, 12, 20));
    final last = cycleFor(d(2026, 12, 25), CycleScheme.tenDay);
    expect(last.start, d(2026, 12, 21));
    expect(last.end, d(2026, 12, 31));
    expect(last.days, 11);
  });

  test('February and leap years end the last cycle correctly', () {
    expect(cycleFor(d(2027, 2, 22), CycleScheme.tenDay).end, d(2027, 2, 28));
    expect(cycleFor(d(2028, 2, 22), CycleScheme.tenDay).end, d(2028, 2, 29));
    expect(
      cycleFor(d(2028, 2, 16), CycleScheme.fifteenDay).end,
      d(2028, 2, 29),
    );
  });

  test('fortnightly cycles', () {
    expect(
      cycleFor(d(2026, 11, 15), CycleScheme.fifteenDay).start,
      d(2026, 11, 1),
    );
    final second = cycleFor(d(2026, 11, 16), CycleScheme.fifteenDay);
    expect(second.start, d(2026, 11, 16));
    expect(second.end, d(2026, 11, 30));
  });

  test('weekly cycles run Monday to Sunday', () {
    // 2026-12-08 is a Tuesday.
    final c = cycleFor(d(2026, 12, 8), CycleScheme.weekly);
    expect(c.start, d(2026, 12, 7));
    expect(c.end, d(2026, 12, 13));
    expect(c.start.weekday, DateTime.monday);
    expect(cycleFor(d(2026, 12, 13), CycleScheme.weekly), c);
  });

  test('next and previous tile the calendar with no gaps or overlaps', () {
    for (final scheme in CycleScheme.values) {
      var c = cycleFor(d(2026, 1, 1), scheme);
      for (var i = 0; i < 60; i++) {
        final n = c.next;
        expect(n.start, addDays(c.end, 1), reason: '${scheme.name} $i');
        expect(n.previous, c);
        c = n;
      }
    }
  });

  test('every day of a year falls in exactly the cycle that contains it', () {
    for (final scheme in CycleScheme.values) {
      for (var day = d(2026, 1, 1); day.year == 2026; day = addDays(day, 1)) {
        final c = cycleFor(day, scheme);
        expect(c.contains(day), isTrue);
        expect(c.contains(addDays(c.start, -1)), isFalse);
        expect(c.contains(addDays(c.end, 1)), isFalse);
      }
    }
  });

  test('dates parse strictly and print as ISO days', () {
    expect(isoDay(d(2026, 3, 9)), '2026-03-09');
    expect(parseIsoDay('2026-03-09'), d(2026, 3, 9));
    expect(parseIsoDay('2026-02-30'), isNull);
    expect(parseIsoDay('9/3/2026'), isNull);
    expect(dayLabel(d(2026, 12, 8)), '8 Dec 2026');
    expect(shortDayLabel(d(2026, 12, 8)), 'Tue 8 Dec');
  });
}
