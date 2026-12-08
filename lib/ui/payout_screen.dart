import 'package:flutter/material.dart';

import '../domain/cycle.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/readings.dart';
import '../domain/statements.dart';
import 'common.dart';
import 'scope.dart';

/// The payout sheet for one cycle, and the button that settles it.
class PayoutScreen extends StatefulWidget {
  const PayoutScreen({required this.today, super.key});

  final DateTime today;

  @override
  State<PayoutScreen> createState() => _PayoutScreenState();
}

class _PayoutScreenState extends State<PayoutScreen> {
  Cycle? _cycle;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final c = book.currency;
    final t = Theme.of(context).textTheme;

    // A scheme change in settings invalidates the cycle being looked at.
    var cycle = _cycle;
    if (cycle == null || cycle.scheme != book.scheme) {
      cycle = cycleFor(widget.today, book.scheme);
    }
    final sheet = payoutSheet(book, cycle);
    final totals = PayoutTotals(sheet);
    final open = !cycle.end.isAfter(widget.today);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous cycle',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _cycle = cycle!.previous),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          cycle.label,
                          style: t.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        Text(book.scheme.label, style: t.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next cycle',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() => _cycle = cycle!.next),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: StatRow([
                    Stat('Members', '${sheet.length}'),
                    Stat('Milk', formatQuantity(totals.quantityMilli)),
                    Stat('Milk value', formatMoney(totals.milkMinor, c)),
                    Stat('Deductions', formatMoney(totals.deductionsMinor, c)),
                    Stat('Paid', formatMoney(totals.paidMinor, c)),
                    Stat('To pay', formatMoney(totals.payableMinor, c)),
                    if (totals.carriedForwardMinor > 0)
                      Stat(
                        'Carried forward',
                        formatMoney(totals.carriedForwardMinor, c),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const Key('record-payout'),
                    onPressed: totals.payableMinor == 0
                        ? null
                        : () => _recordPayout(cycle!, totals, open),
                    icon: const Icon(Icons.done_all),
                    label: const Text('Record payout'),
                  ),
                  OutlinedButton.icon(
                    onPressed: sheet.isEmpty
                        ? null
                        : () => copyText(
                            context,
                            payoutCsv(book, cycle!),
                            'Payout sheet',
                          ),
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy payout sheet (CSV)'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (sheet.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Nothing recorded in this cycle.'),
                ),
              for (final s in sheet) _StatementTile(s: s, currency: c),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _recordPayout(
    Cycle cycle,
    PayoutTotals totals,
    bool open,
  ) async {
    final store = BookScope.read(context);
    final c = store.book.currency;
    final count = totals.statements.where((s) => s.payableMinor > 0).length;
    final ok = await confirm(
      context,
      title: 'Record payout?',
      body:
          '${formatMoney(totals.payableMinor, c)} to $count '
          'member${count == 1 ? '' : 's'}, dated ${cycle.label.split(' – ').last}.'
          '${open ? '' : '\n\nThis cycle has not ended yet: milk taken after '
                    'today will be owed in the next payout.'}',
      action: 'Record payout',
    );
    if (!ok) return;
    final n = await store.recordPayout(cycle);
    if (mounted) showMessage(context, '$n payments recorded.');
  }
}

class _StatementTile extends StatelessWidget {
  const _StatementTile({required this.s, required this.currency});

  final MemberStatement s;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    String m(int v) => formatMoney(v, currency);
    final unit = s.member.milkType.label;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${s.member.code} · ${s.member.name}'),
      subtitle: Text(
        '$unit · ${s.milk.count} can${s.milk.count == 1 ? '' : 's'}${s.milk.refused > 0 ? ' (${s.milk.refused} refused)' : ''} · '
        '${formatQuantity(s.milk.quantityMilli)} · fat '
        '${formatFixed(s.milk.avgFatHundredths, 2)} · SNF '
        '${formatFixed(s.milk.avgSnfHundredths, 2)}\n'
        'Opening ${m(s.openingMinor)} + milk ${m(s.milk.amountMinor)} − '
        'deductions ${m(s.deductionsMinor)} − paid ${m(s.paidMinor)} = '
        '${m(s.closingMinor)}',
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [const Text('To pay'), MoneyText(s.payableMinor, currency)],
      ),
    );
  }
}
