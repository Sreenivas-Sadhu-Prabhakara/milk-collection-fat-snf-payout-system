import 'package:flutter/material.dart';

import '../domain/cycle.dart';
import '../domain/money.dart';
import 'common.dart';
import 'scope.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _name = TextEditingController(
    text: BookScope.read(context).book.centreName,
  );
  final _restore = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _restore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Frame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Collection centre name',
                  ),
                  onChanged: store.setCentreName,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<Currency>(
                  initialValue: book.currency,
                  decoration: const InputDecoration(labelText: 'Currency'),
                  items: [
                    for (final c in Currency.values)
                      DropdownMenuItem(
                        value: c,
                        child: Text('${c.code} (${c.symbol})'),
                      ),
                  ],
                  onChanged: (c) {
                    if (c != null) store.setCurrency(c);
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<CycleScheme>(
                  initialValue: book.scheme,
                  decoration: const InputDecoration(labelText: 'Payout cycle'),
                  items: [
                    for (final s in CycleScheme.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (s) {
                    if (s != null) store.setScheme(s);
                  },
                ),
                const SizedBox(height: 32),
                Text('Backup', style: t.titleLarge),
                const SizedBox(height: 4),
                const Text(
                  'The book lives only on this device. Copy the backup now '
                  'and then and keep it somewhere safe — it is the only copy.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () =>
                      copyText(context, store.backupJson(), 'Backup'),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy backup'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _restore,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Paste a backup here to restore',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: 'Replace the book?',
                      body:
                          'Everything on this device is replaced by the '
                          'pasted backup.',
                      action: 'Restore',
                    );
                    if (!ok) return;
                    final done = await store.restoreBackup(_restore.text);
                    if (!context.mounted) return;
                    showMessage(
                      context,
                      done
                          ? 'Backup restored.'
                          : 'That is not a backup of this app.',
                    );
                    if (done) _name.text = store.book.centreName;
                  },
                  icon: const Icon(Icons.restore),
                  label: const Text('Restore from pasted backup'),
                ),
                const SizedBox(height: 32),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      title: 'Delete everything?',
                      body:
                          'Every member, reading, deduction and payment on '
                          'this device is deleted. There is no other copy.',
                      action: 'Delete everything',
                    );
                    if (ok) {
                      await store.deleteEverything();
                      _name.clear();
                    }
                  },
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Delete everything on this device'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
