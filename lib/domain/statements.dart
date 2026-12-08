/// Everything the book adds up: a shift's totals, a member's passbook, and
/// the payout sheet for a cycle.
library;

import 'book.dart';
import 'cycle.dart';
import 'money.dart';

/// Totals over a set of deliveries.
///
/// Average fat and SNF are weighted by quantity — the way a dairy reads a
/// mixed can — and kept in **hundredths** of a percent for display.
class DeliveryTotals {
  const DeliveryTotals({
    required this.count,
    required this.refused,
    required this.quantityMilli,
    required this.amountMinor,
    required this.avgFatHundredths,
    required this.avgSnfHundredths,
  });

  factory DeliveryTotals.of(Iterable<Delivery> deliveries) {
    var count = 0, refused = 0, qty = 0, amount = 0, fatQty = 0, snfQty = 0;
    for (final d in deliveries) {
      count++;
      if (!d.accepted) {
        refused++;
        continue;
      }
      qty += d.quantityMilli;
      amount += d.amountMinor;
      fatQty += d.fat * d.quantityMilli;
      snfQty += d.snf * d.quantityMilli;
    }
    return DeliveryTotals(
      count: count,
      refused: refused,
      quantityMilli: qty,
      amountMinor: amount,
      avgFatHundredths: qty == 0 ? 0 : divRoundHalfUp(fatQty * 10, qty),
      avgSnfHundredths: qty == 0 ? 0 : divRoundHalfUp(snfQty * 10, qty),
    );
  }

  /// Deliveries recorded, accepted or refused.
  final int count;

  /// Deliveries refused on the chart (below minimum fat or SNF).
  final int refused;

  /// Accepted quantity, thousandths.
  final int quantityMilli;

  /// Amount credited, minor units.
  final int amountMinor;

  final int avgFatHundredths;
  final int avgSnfHundredths;

  /// Average rate paid per unit, minor units.
  int get avgRateMinor => quantityMilli == 0
      ? 0
      : divRoundHalfUp(amountMinor * 1000, quantityMilli);
}

/// One line of a member's passbook.
class PassbookLine {
  const PassbookLine({
    required this.day,
    required this.description,
    required this.creditMinor,
    required this.debitMinor,
    required this.balanceMinor,
    this.delivery,
    this.adjustment,
  });

  final DateTime day;
  final String description;
  final int creditMinor;
  final int debitMinor;

  /// Running balance after this line: what the centre owes the member.
  /// Negative means the member owes the centre (an advance not yet earned).
  final int balanceMinor;

  final Delivery? delivery;
  final Adjustment? adjustment;
}

/// Sort order inside one day: morning milk, evening milk, deductions,
/// payments — so a payout dated the same day as the last shift settles it.
int _rank(Delivery? d, Adjustment? a) {
  if (d != null) return d.shift == Shift.morning ? 0 : 1;
  return a!.kind == AdjustmentKind.deduction ? 2 : 3;
}

/// The member's whole passbook, oldest first, with a running balance.
List<PassbookLine> passbookFor(Book book, String memberId) {
  final items = <(DateTime, int, Delivery?, Adjustment?)>[
    for (final d in book.deliveries)
      if (d.memberId == memberId) (d.day, _rank(d, null), d, null),
    for (final a in book.adjustments)
      if (a.memberId == memberId) (a.day, _rank(null, a), null, a),
  ];
  items.sort((x, y) {
    final byDay = x.$1.compareTo(y.$1);
    return byDay != 0 ? byDay : x.$2.compareTo(y.$2);
  });

  var balance = 0;
  final lines = <PassbookLine>[];
  for (final (day, _, d, a) in items) {
    if (d != null) {
      balance += d.amountMinor;
      lines.add(
        PassbookLine(
          day: day,
          description: d.accepted
              ? '${d.shift.short} milk'
              : '${d.shift.short} milk refused',
          creditMinor: d.amountMinor,
          debitMinor: 0,
          balanceMinor: balance,
          delivery: d,
        ),
      );
    } else {
      balance -= a!.amountMinor;
      lines.add(
        PassbookLine(
          day: day,
          description: a.note.isEmpty
              ? a.kind.label
              : '${a.kind.label}: ${a.note}',
          creditMinor: 0,
          debitMinor: a.amountMinor,
          balanceMinor: balance,
          adjustment: a,
        ),
      );
    }
  }
  return lines;
}

/// The member's balance taking in everything dated before [day], or
/// everything at all when [day] is null.
int balanceFor(Book book, String memberId, {DateTime? before}) {
  var balance = 0;
  for (final d in book.deliveries) {
    if (d.memberId == memberId && (before == null || d.day.isBefore(before))) {
      balance += d.amountMinor;
    }
  }
  for (final a in book.adjustments) {
    if (a.memberId == memberId && (before == null || a.day.isBefore(before))) {
      balance -= a.amountMinor;
    }
  }
  return balance;
}

/// One member's line on the payout sheet for a cycle.
///
/// opening + milk − deductions = due; due − paid = closing.
/// payable is what is still to be handed over now; a negative closing (more
/// deducted than earned) carries into the next cycle's opening balance.
class MemberStatement {
  const MemberStatement({
    required this.member,
    required this.openingMinor,
    required this.milk,
    required this.deductionsMinor,
    required this.paidMinor,
  });

  final Member member;
  final int openingMinor;
  final DeliveryTotals milk;
  final int deductionsMinor;
  final int paidMinor;

  int get dueMinor => openingMinor + milk.amountMinor - deductionsMinor;
  int get closingMinor => dueMinor - paidMinor;
  int get payableMinor => closingMinor > 0 ? closingMinor : 0;

  /// Whether this member has anything at all to show for the cycle.
  bool get isActive =>
      openingMinor != 0 ||
      milk.count > 0 ||
      deductionsMinor != 0 ||
      paidMinor != 0;
}

MemberStatement statementFor(Book book, Member member, Cycle cycle) {
  final inCycle = book.deliveries.where(
    (d) => d.memberId == member.id && cycle.contains(d.day),
  );
  var deductions = 0, paid = 0;
  for (final a in book.adjustments) {
    if (a.memberId != member.id || !cycle.contains(a.day)) continue;
    if (a.kind == AdjustmentKind.deduction) {
      deductions += a.amountMinor;
    } else {
      paid += a.amountMinor;
    }
  }
  return MemberStatement(
    member: member,
    openingMinor: balanceFor(book, member.id, before: cycle.start),
    milk: DeliveryTotals.of(inCycle),
    deductionsMinor: deductions,
    paidMinor: paid,
  );
}

/// The payout sheet: one statement per member with any activity, by code.
List<MemberStatement> payoutSheet(Book book, Cycle cycle) => [
  for (final m in book.members)
    if (statementFor(book, m, cycle) case final s when s.isActive) s,
];

class PayoutTotals {
  const PayoutTotals(this.statements);
  final List<MemberStatement> statements;

  int _sum(int Function(MemberStatement) f) =>
      statements.fold<int>(0, (t, s) => t + f(s));

  int get quantityMilli => _sum((s) => s.milk.quantityMilli);
  int get milkMinor => _sum((s) => s.milk.amountMinor);
  int get deductionsMinor => _sum((s) => s.deductionsMinor);
  int get paidMinor => _sum((s) => s.paidMinor);
  int get payableMinor => _sum((s) => s.payableMinor);

  /// Members whose deductions exceed what they are owed, carried forward.
  int get carriedForwardMinor =>
      _sum((s) => s.closingMinor < 0 ? -s.closingMinor : 0);
}

/// Payments that settle every positive balance on the sheet, dated the last
/// day of the cycle. Running it twice creates nothing the second time,
/// because the first run's payments bring every payable to zero.
List<Adjustment> payoutPayments(
  Book book,
  Cycle cycle,
  String Function() newId,
) => [
  for (final s in payoutSheet(book, cycle))
    if (s.payableMinor > 0)
      Adjustment(
        id: newId(),
        memberId: s.member.id,
        day: cycle.end,
        kind: AdjustmentKind.payment,
        amountMinor: s.payableMinor,
        note: 'Payout ${cycle.label}',
        cycleKey: cycle.key,
      ),
];
