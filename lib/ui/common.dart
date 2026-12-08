import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/money.dart';
import '../domain/readings.dart';
import 'theme.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Copies [text] for pasting into a chat app, a spreadsheet or a note.
Future<void> copyText(BuildContext context, String text, String what) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showMessage(context, '$what copied.');
  } on Exception {
    if (context.mounted) {
      showMessage(context, 'This device would not allow copying.');
    }
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Digits plus one decimal separator.
final decimalInput = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
];

/// Money typed as `250` or `250.50` → minor units; null if not a valid
/// positive amount.
int? parseMoney(String text) {
  final v = parseFixed(text, 2);
  return v == null || v <= 0 ? null : v;
}

/// A signed amount in credit (green) or debit (red) ink.
class MoneyText extends StatelessWidget {
  const MoneyText(this.minor, this.currency, {this.style, super.key});

  final int minor;
  final Currency currency;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyLarge;
    return Text(
      formatMoney(minor, currency),
      style: base?.copyWith(
        color: minor < 0 ? AppTheme.debitInk : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// A label over a big number, for totals rows.
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: t.labelMedium),
        Text(
          value,
          style: t.titleMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Wraps [Stat]s so they reflow on a narrow phone.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key});
  final List<Stat> stats;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 24, runSpacing: 12, children: stats);
}

/// Keeps wide screens readable.
class Frame extends StatelessWidget {
  const Frame({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 880),
      child: child,
    ),
  );
}
