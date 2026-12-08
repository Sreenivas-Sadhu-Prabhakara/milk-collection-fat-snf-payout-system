import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:milk_collection/domain/book.dart';
import 'package:milk_collection/domain/cycle.dart';
import 'package:milk_collection/domain/export.dart';
import 'package:milk_collection/domain/rate_chart.dart';
import 'package:milk_collection/domain/statements.dart';

DateTime d(int m, int day) => DateTime.utc(2026, m, day);

const chart = RateChart(
  unit: ChartUnit.litre,
  fatPricePerKgMinor: 34000,
  snfPricePerKgMinor: 23000,
  kgPerLitreMilli: 1030,
  fatMin: 30,
  fatMax: 60,
  snfMin: 80,
  snfMax: 95,
);

const ravi = Member(id: 'm1', code: 1, name: 'Ravi', milkType: MilkType.cow);
const sita = Member(id: 'm2', code: 2, name: 'Sita', milkType: MilkType.cow);
const idle = Member(id: 'm3', code: 3, name: 'Idle', milkType: MilkType.cow);

var _n = 0;
Delivery deliver(
  Member m,
  DateTime day,
  Shift shift,
  int qty,
  int fat,
  int snf,
) {
  final p = priceDelivery(chart, quantityMilli: qty, fat: fat, snf: snf);
  return Delivery(
    id: 'd${_n++}',
    memberId: m.id,
    day: day,
    shift: shift,
    milkType: m.milkType,
    unit: chart.unit,
    quantityMilli: qty,
    fat: fat,
    snf: snf,
    outcome: p.lookup.outcome,
    rateMinor: p.lookup.rateMinor ?? 0,
    amountMinor: p.amountMinor,
  );
}

Adjustment deduct(Member m, DateTime day, int amount, [String note = '']) =>
    Adjustment(
      id: 'a${_n++}',
      memberId: m.id,
      day: day,
      kind: AdjustmentKind.deduction,
      amountMinor: amount,
      note: note,
    );

Book sample() {
  var b = const Book(cowChart: chart).withMember(sita).withMember(ravi);
  b = b.withMember(idle);
  for (final x in [
    deliver(ravi, d(11, 25), Shift.morning, 5000, 35, 85), // 161.95
    deliver(ravi, d(12, 1), Shift.morning, 10000, 35, 85), // 323.90
    deliver(ravi, d(12, 1), Shift.evening, 8000, 40, 86), // 8 x 34.38
    deliver(ravi, d(12, 2), Shift.morning, 6000, 25, 85), // refused
    deliver(sita, d(12, 3), Shift.morning, 2000, 45, 90), // 2 x 37.08
  ]) {
    b = b.withDelivery(x);
  }
  return b
      .withAdjustment(deduct(ravi, d(12, 5), 50000, 'cattle feed'))
      .withAdjustment(deduct(sita, d(12, 4), 10000, 'advance'));
}

void main() {
  final cycle = cycleFor(d(12, 1), CycleScheme.tenDay);

  test('the sample prices are what the chart says', () {
    expect(chart.formulaRate(40, 86), 3438);
    expect(chart.formulaRate(45, 90), 3708);
  });

  group('delivery totals', () {
    test('weighted averages leave refused milk out', () {
      final b = sample();
      final t = DeliveryTotals.of(
        b.deliveries.where(
          (x) => x.memberId == ravi.id && cycle.contains(x.day),
        ),
      );
      expect(t.count, 3);
      expect(t.refused, 1);
      expect(t.quantityMilli, 18000);
      expect(t.amountMinor, 32390 + 27504);
      // (3.5 x 10 + 4.0 x 8) / 18 = 3.7222 -> 3.72
      expect(t.avgFatHundredths, 372);
      // (8.5 x 10 + 8.6 x 8) / 18 = 8.5444 -> 8.54
      expect(t.avgSnfHundredths, 854);
      expect(t.avgRateMinor, 3327); // 598.94 / 18
    });

    test('empty totals are zero, not a division by zero', () {
      final t = DeliveryTotals.of(const <Delivery>[]);
      expect(t.avgFatHundredths, 0);
      expect(t.avgRateMinor, 0);
    });
  });

  group('one can per member per shift', () {
    test('a re-test replaces the earlier reading for that shift', () {
      var b = sample();
      final before = b.deliveries.length;
      b = b.withDelivery(deliver(ravi, d(12, 1), Shift.morning, 10000, 40, 85));
      expect(b.deliveries.length, before);
      expect(b.deliveryAt(ravi.id, d(12, 1), Shift.morning)!.fat, 40);
      expect(b.deliveryAt(ravi.id, d(12, 1), Shift.evening)!.fat, 40);
    });

    test('changing the chart never reprices a recorded delivery', () {
      final b = sample().withChart(
        MilkType.cow,
        chart.copyWith(fatPricePerKgMinor: 99900),
      );
      expect(
        b.deliveryAt(ravi.id, d(12, 1), Shift.morning)!.amountMinor,
        32390,
      );
    });
  });

  group('passbook', () {
    test(
      'runs oldest first with a running balance; milk before deductions',
      () {
        final lines = passbookFor(sample(), ravi.id);
        expect(lines.map((l) => l.description).toList(), [
          'AM milk',
          'AM milk',
          'PM milk',
          'AM milk refused',
          'Deduction: cattle feed',
        ]);
        expect(lines.first.balanceMinor, 16195);
        expect(lines.last.balanceMinor, 16195 + 32390 + 27504 - 50000);
        expect(lines.last.balanceMinor, balanceFor(sample(), ravi.id));
      },
    );

    test('balance before a day leaves that day out', () {
      expect(balanceFor(sample(), ravi.id, before: d(12, 1)), 16195);
    });
  });

  group('payout sheet', () {
    test('opening + milk - deductions - paid = closing', () {
      final sheet = payoutSheet(sample(), cycle);
      expect(sheet.map((s) => s.member.code), [1, 2]); // idle left out
      final r = sheet.first;
      expect(r.openingMinor, 16195);
      expect(r.milk.amountMinor, 59894);
      expect(r.deductionsMinor, 50000);
      expect(r.dueMinor, 26089);
      expect(r.payableMinor, 26089);
    });

    test('deductions above earnings carry forward, never pay negative', () {
      final s = payoutSheet(sample(), cycle)[1];
      expect(s.milk.amountMinor, 7416);
      expect(s.closingMinor, 7416 - 10000);
      expect(s.payableMinor, 0);
      expect(PayoutTotals([s]).carriedForwardMinor, 2584);
      // The shortfall opens the next cycle.
      expect(statementFor(sample(), sita, cycle.next).openingMinor, -2584);
    });

    test('recording the payout settles every positive balance, once', () {
      var b = sample();
      var n = 0;
      final payments = payoutPayments(b, cycle, () => 'p${n++}');
      expect(payments.length, 1);
      expect(payments.single.amountMinor, 26089);
      expect(payments.single.day, cycle.end);
      expect(payments.single.cycleKey, 'tenDay:2026-12-01');
      for (final p in payments) {
        b = b.withAdjustment(p);
      }
      final after = payoutSheet(b, cycle);
      expect(after.first.paidMinor, 26089);
      expect(after.first.payableMinor, 0);
      expect(payoutPayments(b, cycle, () => 'x'), isEmpty);
      expect(balanceFor(b, ravi.id), 0);
      expect(statementFor(b, ravi, cycle.next).openingMinor, 0);
    });

    test('totals add up across members', () {
      final t = PayoutTotals(payoutSheet(sample(), cycle));
      expect(t.quantityMilli, 20000);
      expect(t.milkMinor, 59894 + 7416);
      expect(t.deductionsMinor, 60000);
      expect(t.payableMinor, 26089);
    });
  });

  group('book', () {
    test('survives a JSON round trip', () {
      final b = sample();
      final back = Book.fromJson(jsonDecode(jsonEncode(b.toJson())));
      expect(back.members.map((m) => m.code), [1, 2, 3]);
      expect(back.deliveries.length, b.deliveries.length);
      expect(back.adjustments.length, 2);
      expect(payoutCsv(back, cycle), payoutCsv(b, cycle));
    });

    test('drops unreadable records instead of guessing', () {
      final back = Book.fromJson({
        'members': [
          {'id': 'x', 'code': 'one', 'name': 'bad'},
          ravi.toJson(),
        ],
        'deliveries': [
          {'id': 'y', 'memberId': 'm1', 'day': '2026-13-01'},
        ],
        'adjustments': [
          {'id': 'z', 'memberId': 'm1', 'day': '2026-12-01', 'amountMinor': -5},
        ],
      });
      expect(back.members.single.name, 'Ravi');
      expect(back.deliveries, isEmpty);
      expect(back.adjustments, isEmpty);
      expect(Book.fromJson('nonsense').members, isEmpty);
    });

    test('a member with history cannot be removed', () {
      final b = sample();
      expect(b.canRemoveMember(ravi.id), isFalse);
      expect(b.withoutMember(ravi.id).members.length, 3);
      expect(b.withoutMember(idle.id).members.length, 2);
      expect(b.nextCode, 4);
      expect(b.memberByCode(2)!.name, 'Sita');
    });
  });

  group('export', () {
    test('payout CSV has one row per active member, numbers ungrouped', () {
      final csv = payoutCsv(sample(), cycle).trim().split('\n');
      expect(csv.length, 3);
      expect(csv[0], startsWith('cycle_start,cycle_end,code,name'));
      expect(
        csv[1],
        '2026-12-01,2026-12-10,1,Ravi,Cow,3,1,18.00,3.72,8.54,'
        '161.95,598.94,500.00,0.00,260.89,260.89,INR',
      );
    });

    test('CSV quotes commas and quotes in names', () {
      expect(csvField('Rao, K "Sr"'), '"Rao, K ""Sr"""');
      expect(csvField('plain'), 'plain');
    });

    test('passbook text for a cycle shows opening and closing', () {
      final text = passbookText(sample(), ravi, cycle: cycle);
      expect(text, contains('Member 1 · Ravi'));
      expect(text, contains('Opening balance ₹161.95'));
      expect(
        text,
        contains('Tue 1 Dec AM milk 10.00 L F3.5 S8.5 @₹32.39  +₹323.90'),
      );
      expect(text, contains('-₹500.00'));
      expect(text.trim().split('\n').last, 'Balance ₹260.89');
    });

    test('shift register CSV', () {
      final csv = shiftCsv(
        sample(),
        d(12, 1),
        Shift.evening,
      ).trim().split('\n');
      expect(csv.length, 2);
      expect(
        csv[1],
        '2026-12-01,PM,1,Ravi,Cow,8.00,L,4.0,8.6,ok,34.38,275.04,INR',
      );
    });
  });
}
