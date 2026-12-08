/// Plain-text and CSV copies of the book, for the notice board, the
/// accountant, or the member's own phone.
library;

import 'book.dart';
import 'cycle.dart';
import 'dates.dart';
import 'money.dart';
import 'readings.dart';
import 'statements.dart';

String csvField(String value) {
  if (!value.contains(RegExp('[",\n\r]'))) return value;
  return '"${value.replaceAll('"', '""')}"';
}

String _row(List<String> fields) => fields.map(csvField).join(',');

/// The payout sheet as CSV. Amounts are plain decimals without symbol or
/// grouping so a spreadsheet reads them as numbers.
String payoutCsv(Book book, Cycle cycle) {
  final c = book.currency;
  String m(int v) => formatMoney(v, c, symbol: false).replaceAll(',', '');
  final sheet = payoutSheet(book, cycle);
  final out = <String>[
    _row([
      'cycle_start', 'cycle_end', 'code', 'name', 'milk_type', //
      'deliveries', 'refused', 'quantity', 'avg_fat', 'avg_snf',
      'opening', 'milk_amount', 'deductions', 'paid', 'closing', 'payable',
      'currency',
    ]),
    for (final s in sheet)
      _row([
        isoDay(cycle.start),
        isoDay(cycle.end),
        '${s.member.code}',
        s.member.name,
        s.member.milkType.label,
        '${s.milk.count}',
        '${s.milk.refused}',
        formatQuantity(s.milk.quantityMilli),
        formatFixed(s.milk.avgFatHundredths, 2),
        formatFixed(s.milk.avgSnfHundredths, 2),
        m(s.openingMinor),
        m(s.milk.amountMinor),
        m(s.deductionsMinor),
        m(s.paidMinor),
        m(s.closingMinor),
        m(s.payableMinor),
        c.code,
      ]),
  ];
  return '${out.join('\n')}\n';
}

/// A member's passbook as text, short enough to read out or send by SMS.
String passbookText(Book book, Member member, {Cycle? cycle}) {
  final c = book.currency;
  final lines = passbookFor(
    book,
    member.id,
  ).where((l) => cycle == null || cycle.contains(l.day)).toList();
  final opening = cycle == null
      ? 0
      : balanceFor(book, member.id, before: cycle.start);
  final buf = StringBuffer()
    ..writeln(book.centreName.isEmpty ? 'Milk passbook' : book.centreName)
    ..writeln('Member ${member.code} · ${member.name}');
  if (cycle != null) {
    buf
      ..writeln('Cycle ${cycle.label}')
      ..writeln('Opening balance ${formatMoney(opening, c)}');
  }
  for (final l in lines) {
    final d = l.delivery;
    final detail = d == null
        ? ''
        : ' ${formatQuantity(d.quantityMilli)} ${d.unit.symbol}'
              ' F${formatPercent(d.fat)} S${formatPercent(d.snf)}'
              ' @${formatMoney(d.rateMinor, c)}';
    final amount = l.creditMinor > 0
        ? '+${formatMoney(l.creditMinor, c)}'
        : l.debitMinor > 0
        ? '-${formatMoney(l.debitMinor, c)}'
        : formatMoney(0, c);
    buf.writeln(
      '${shortDayLabel(l.day)} ${l.description}$detail  $amount'
      '  bal ${formatMoney(l.balanceMinor, c)}',
    );
  }
  final closing = cycle == null
      ? balanceFor(book, member.id)
      : balanceFor(book, member.id, before: addDays(cycle.end, 1));
  buf.writeln('Balance ${formatMoney(closing, c)}');
  return buf.toString();
}

/// One shift's collection register as CSV.
String shiftCsv(Book book, DateTime day, Shift shift) {
  final c = book.currency;
  final rows = book.deliveriesAt(day, shift)
    ..sort((a, b) {
      final ma = book.memberById(a.memberId)?.code ?? 0;
      final mb = book.memberById(b.memberId)?.code ?? 0;
      return ma.compareTo(mb);
    });
  final out = <String>[
    _row([
      'date', 'shift', 'code', 'name', 'milk_type', 'quantity', 'unit', //
      'fat', 'snf', 'result', 'rate', 'amount', 'currency',
    ]),
    for (final d in rows)
      _row([
        isoDay(d.day),
        d.shift.short,
        '${book.memberById(d.memberId)?.code ?? ''}',
        book.memberById(d.memberId)?.name ?? '',
        d.milkType.label,
        formatQuantity(d.quantityMilli),
        d.unit.symbol,
        formatPercent(d.fat),
        formatPercent(d.snf),
        d.outcome.name,
        formatMoney(d.rateMinor, c, symbol: false).replaceAll(',', ''),
        formatMoney(d.amountMinor, c, symbol: false).replaceAll(',', ''),
        c.code,
      ]),
  ];
  return '${out.join('\n')}\n';
}
