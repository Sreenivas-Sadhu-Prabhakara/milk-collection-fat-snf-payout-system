import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/dates.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/rate_chart.dart';
import '../domain/readings.dart';
import '../domain/statements.dart';
import 'common.dart';
import 'scope.dart';
import 'theme.dart';

/// The counter screen: one member's can at a time, for one shift.
class CollectScreen extends StatefulWidget {
  const CollectScreen({required this.today, super.key});

  final DateTime today;

  @override
  State<CollectScreen> createState() => _CollectScreenState();
}

class _CollectScreenState extends State<CollectScreen> {
  late DateTime _day = widget.today;
  late Shift _shift = DateTime.now().hour < 12 ? Shift.morning : Shift.evening;

  final _code = TextEditingController();
  final _qty = TextEditingController();
  final _fat = TextEditingController();
  final _snf = TextEditingController();
  final _codeFocus = FocusNode();

  @override
  void dispose() {
    for (final c in [_code, _qty, _fat, _snf]) {
      c.dispose();
    }
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime.utc(2000),
      lastDate: addDays(widget.today, 1),
    );
    if (picked != null) setState(() => _day = dayOf(picked));
  }

  Future<void> _save(Member member, int qty, int fat, int snf) async {
    final store = BookScope.read(context);
    final saved = await store.recordDelivery(
      member: member,
      day: _day,
      shift: _shift,
      quantityMilli: qty,
      fat: fat,
      snf: snf,
    );
    if (!mounted) return;
    if (saved == null) {
      showMessage(context, 'Those readings are out of range.');
      return;
    }
    final c = store.book.currency;
    showMessage(
      context,
      saved.accepted
          ? '${member.code} ${member.name}: ${formatMoney(saved.amountMinor, c)} credited.'
          : '${member.code} ${member.name}: milk refused, recorded at zero.',
    );
    for (final c in [_code, _qty, _fat, _snf]) {
      c.clear();
    }
    _codeFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    final t = Theme.of(context).textTheme;

    final code = int.tryParse(_code.text.trim());
    final member = code == null ? null : book.memberByCode(code);
    final chart = member == null ? null : book.chartFor(member.milkType);
    final qty = parseFixed(_qty.text, quantityDecimals);
    final fat = parseFixed(_fat.text, percentDecimals);
    final snf = parseFixed(_snf.text, percentDecimals);
    final earlier = member == null
        ? null
        : book.deliveryAt(member.id, _day, _shift);

    PricedDelivery? priced;
    if (chart != null && qty != null && qty > 0 && fat != null && snf != null) {
      priced = priceDelivery(chart, quantityMilli: qty, fat: fat, snf: snf);
    }

    final shiftRows = book.deliveriesAt(_day, _shift).reversed.toList();
    final totals = DeliveryTotals.of(shiftRows);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDay,
                    icon: const Icon(Icons.event),
                    label: Text(dayLabel(_day)),
                  ),
                  SegmentedButton<Shift>(
                    segments: [
                      for (final s in Shift.values)
                        ButtonSegment(value: s, label: Text(s.label)),
                    ],
                    selected: {_shift},
                    onSelectionChanged: (s) => setState(() => _shift = s.first),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (book.members.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No members yet. Add your farmers on the Members tab, '
                      'and set your rate chart, before the first shift.',
                    ),
                  ),
                ),
              TextField(
                key: const Key('code'),
                controller: _code,
                focusNode: _codeFocus,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Member number',
                  helperText: member == null
                      ? (code == null ? ' ' : 'No member with number $code')
                      : '${member.name} · ${member.milkType.label} milk',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('qty'),
                      controller: _qty,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: decimalInput,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Quantity (${chart?.unit.symbol ?? 'L'})',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('fat'),
                      controller: _fat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: decimalInput,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Fat %'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('snf'),
                      controller: _snf,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: decimalInput,
                      decoration: const InputDecoration(labelText: 'SNF %'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Preview(
                priced: priced,
                chart: chart,
                currency: c,
                earlier: earlier,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('save'),
                onPressed: (member != null && priced != null)
                    ? () => _save(member, qty!, fat!, snf!)
                    : null,
                icon: const Icon(Icons.check),
                label: Text(earlier == null ? 'Save' : 'Replace reading'),
              ),
              const SizedBox(height: 24),
              Text(
                '${_shift.label} shift · ${shortDayLabel(_day)}',
                style: t.titleLarge,
              ),
              const SizedBox(height: 8),
              StatRow([
                Stat('Cans', '${totals.count}'),
                Stat(
                  'Accepted',
                  '${formatQuantity(totals.quantityMilli)} '
                      '${shiftRows.isEmpty ? 'L' : shiftRows.first.unit.symbol}',
                ),
                Stat('Amount', formatMoney(totals.amountMinor, c)),
                Stat('Avg fat', formatFixed(totals.avgFatHundredths, 2)),
                Stat('Avg SNF', formatFixed(totals.avgSnfHundredths, 2)),
                Stat('Refused', '${totals.refused}'),
              ]),
              const SizedBox(height: 8),
              if (shiftRows.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => copyText(
                      context,
                      shiftCsv(book, _day, _shift),
                      'Shift register',
                    ),
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy shift register (CSV)'),
                  ),
                ),
              for (final d in shiftRows) _DeliveryTile(delivery: d),
            ],
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.priced,
    required this.chart,
    required this.currency,
    required this.earlier,
  });

  final PricedDelivery? priced;
  final RateChart? chart;
  final Currency currency;
  final Delivery? earlier;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = priced;
    final lines = <Widget>[];
    if (p == null) {
      lines.add(
        Text(
          'Enter member number, quantity, fat and SNF to see the rate.',
          style: t.bodyMedium,
        ),
      );
    } else if (!p.lookup.accepted) {
      final what = p.lookup.outcome == RateOutcome.belowFat
          ? 'Fat is below the chart minimum of ${formatPercent(chart!.fatMin)}%'
          : 'SNF is below the chart minimum of ${formatPercent(chart!.snfMin)}%';
      lines.add(
        Text(
          '$what. Saving records the can as refused, at zero.',
          style: t.titleMedium?.copyWith(color: AppTheme.debitInk),
        ),
      );
    } else {
      lines.add(
        Text(
          'Rate ${formatMoney(p.lookup.rateMinor!, currency)} per '
          '${chart!.unit.word}  ·  Amount ${formatMoney(p.amountMinor, currency)}',
          key: const Key('preview'),
          style: t.titleMedium,
        ),
      );
      if (p.lookup.outcome == RateOutcome.capped) {
        lines.add(
          Text(
            'Above the top of the chart: paid at fat '
            '${formatPercent(p.lookup.fat!)} / SNF ${formatPercent(p.lookup.snf!)}.',
          ),
        );
      }
    }
    final e = earlier;
    if (e != null) {
      lines.add(
        Text(
          'Already recorded this shift: ${formatQuantity(e.quantityMilli)} '
          '${e.unit.symbol}, fat ${formatPercent(e.fat)}, SNF '
          '${formatPercent(e.snf)}. Saving replaces it.',
          style: t.bodyMedium?.copyWith(color: AppTheme.debitInk),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: lines,
        ),
      ),
    );
  }
}

class _DeliveryTile extends StatelessWidget {
  const _DeliveryTile({required this.delivery});

  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final d = delivery;
    final m = book.memberById(d.memberId);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${m?.code ?? '?'} · ${m?.name ?? 'Unknown'}'),
      subtitle: Text(
        '${formatQuantity(d.quantityMilli)} ${d.unit.symbol} · fat '
        '${formatPercent(d.fat)} · SNF ${formatPercent(d.snf)}'
        '${d.accepted ? ' · @${formatMoney(d.rateMinor, book.currency)}' : ' · refused'}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MoneyText(d.amountMinor, book.currency),
          IconButton(
            tooltip: 'Delete this reading',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Delete this reading?',
                body:
                    'The amount comes off ${m?.name ?? 'the member'}\'s passbook.',
                action: 'Delete',
              );
              if (ok) await store.deleteDelivery(d.id);
            },
          ),
        ],
      ),
    );
  }
}
