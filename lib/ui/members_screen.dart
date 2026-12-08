import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/cycle.dart';
import '../domain/dates.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/rate_chart.dart';
import '../domain/readings.dart';
import '../domain/statements.dart';
import 'common.dart';
import 'scope.dart';
import 'theme.dart';

class MembersScreen extends StatelessWidget {
  const MembersScreen({required this.today, super.key});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    return Scaffold(
      body: book.members.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No members yet. Add the first farmer below.'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88),
              children: [
                for (final m in book.members)
                  Frame(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${m.code}')),
                      title: Text(m.name),
                      subtitle: Text(
                        '${m.milkType.label}${m.phone.isEmpty ? '' : ' · ${m.phone}'}',
                      ),
                      trailing: MoneyText(
                        balanceFor(book, m.id),
                        book.currency,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              MemberScreen(memberId: m.id, today: today),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showMemberDialog(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add member'),
      ),
    );
  }
}

/// Adds a member, or edits [existing].
Future<void> showMemberDialog(BuildContext context, {Member? existing}) {
  final store = BookScope.read(context);
  final code = TextEditingController(
    text: '${existing?.code ?? store.book.nextCode}',
  );
  final name = TextEditingController(text: existing?.name ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  var type = existing?.milkType ?? MilkType.cow;
  String? error;

  return showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(existing == null ? 'Add member' : 'Edit member'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('member-code'),
                controller: code,
                enabled: existing == null,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Member number'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('member-name'),
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<MilkType>(
                segments: [
                  for (final t in MilkType.values)
                    ButtonSegment(value: t, label: Text(t.label)),
                ],
                selected: {type},
                onSelectionChanged: (s) => setState(() => type = s.first),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: AppTheme.debitInk)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (existing != null) {
                if (name.text.trim().isEmpty) {
                  setState(() => error = 'Enter a name.');
                  return;
                }
                await store.updateMember(
                  existing.copyWith(
                    name: name.text.trim(),
                    phone: phone.text.trim(),
                    milkType: type,
                  ),
                );
                if (context.mounted) Navigator.pop(context);
                return;
              }
              final n = int.tryParse(code.text.trim());
              if (n == null || n <= 0) {
                setState(() => error = 'Member number must be a whole number.');
                return;
              }
              if (store.book.memberByCode(n) != null) {
                setState(() => error = 'Number $n is already taken.');
                return;
              }
              if (name.text.trim().isEmpty) {
                setState(() => error = 'Enter a name.');
                return;
              }
              await store.addMember(
                code: n,
                name: name.text,
                milkType: type,
                phone: phone.text,
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

/// One member's passbook.
class MemberScreen extends StatelessWidget {
  const MemberScreen({required this.memberId, required this.today, super.key});

  final String memberId;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final member = book.memberById(memberId);
    if (member == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final c = book.currency;
    final lines = passbookFor(book, member.id).reversed.toList();
    final cycle = cycleFor(today, book.scheme);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('${member.code} · ${member.name}'),
        actions: [
          IconButton(
            tooltip: 'Edit member',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showMemberDialog(context, existing: member),
          ),
          if (book.canRemoveMember(member.id))
            IconButton(
              tooltip: 'Remove member',
              icon: const Icon(Icons.person_remove_outlined),
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Remove ${member.name}?',
                  body: 'Nothing is recorded against this member yet.',
                  action: 'Remove',
                );
                if (!ok || !context.mounted) return;
                await store.removeMember(member.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Balance', style: t.labelLarge),
                MoneyText(
                  balanceFor(book, member.id),
                  c,
                  style: t.headlineMedium,
                ),
                Text(
                  'What the centre owes ${member.name}. Below zero means '
                  'deductions are ahead of milk earned.',
                  style: t.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _adjust(context, member, AdjustmentKind.deduction),
                      icon: const Icon(Icons.remove_circle_outline),
                      label: const Text('Add deduction'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _adjust(context, member, AdjustmentKind.payment),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Record payment'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => copyText(
                        context,
                        passbookText(book, member, cycle: cycle),
                        'Passbook for this cycle',
                      ),
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy this cycle'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => copyText(
                        context,
                        passbookText(book, member),
                        'Full passbook',
                      ),
                      icon: const Icon(Icons.copy_all),
                      label: const Text('Copy full passbook'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Passbook, newest first', style: t.titleMedium),
                if (lines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Nothing recorded yet.'),
                  ),
                for (final l in lines) _PassbookTile(line: l, currency: c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _adjust(
    BuildContext context,
    Member member,
    AdjustmentKind kind,
  ) async {
    final store = BookScope.read(context);
    final amount = TextEditingController();
    final note = TextEditingController();
    var day = today;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(
            kind == AdjustmentKind.deduction
                ? 'Add deduction'
                : 'Record payment',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('adj-amount'),
                  controller: amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: decimalInput,
                  decoration: InputDecoration(
                    labelText: 'Amount (${store.book.currency.symbol})',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('adj-note'),
                  controller: note,
                  decoration: InputDecoration(
                    labelText: kind == AdjustmentKind.deduction
                        ? 'What for (cattle feed, advance, ...)'
                        : 'Note (cash, bank, ...)',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: day,
                      firstDate: DateTime.utc(2000),
                      lastDate: addDays(today, 1),
                    );
                    if (picked != null) setState(() => day = dayOf(picked));
                  },
                  icon: const Icon(Icons.event),
                  label: Text(dayLabel(day)),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    style: const TextStyle(color: AppTheme.debitInk),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final v = parseMoney(amount.text);
                if (v == null || v > maxAmountMinor) {
                  setState(() => error = 'Enter an amount, e.g. 250 or 250.50');
                  return;
                }
                await store.addAdjustment(
                  memberId: member.id,
                  day: day,
                  kind: kind,
                  amountMinor: v,
                  note: note.text,
                );
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PassbookTile extends StatelessWidget {
  const _PassbookTile({required this.line, required this.currency});

  final PassbookLine line;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.read(context);
    final d = line.delivery;
    final a = line.adjustment;
    final detail = d == null
        ? ''
        : ' · ${formatQuantity(d.quantityMilli)} ${d.unit.symbol}, fat '
              '${formatPercent(d.fat)}, SNF ${formatPercent(d.snf)}'
              '${d.accepted ? ' @ ${formatMoney(d.rateMinor, currency)}' : ''}';
    final credit = line.creditMinor > 0 || (d != null);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${shortDayLabel(line.day)} · ${line.description}'),
      subtitle: Text(
        '${detail.isEmpty ? '' : '${detail.substring(3)}\n'}'
        'Balance ${formatMoney(line.balanceMinor, currency)}',
      ),
      isThreeLine: detail.isNotEmpty,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            credit
                ? '+${formatMoney(line.creditMinor, currency)}'
                : '-${formatMoney(line.debitMinor, currency)}',
            style: TextStyle(
              color: credit ? AppTheme.creditInk : AppTheme.debitInk,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (a != null)
            IconButton(
              tooltip: 'Delete this line',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Delete this ${a.kind.label.toLowerCase()}?',
                  body: 'The balance is recalculated without it.',
                  action: 'Delete',
                );
                if (ok) await store.deleteAdjustment(a.id);
              },
            ),
        ],
      ),
    );
  }
}
