import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/rate_chart.dart';
import '../domain/readings.dart';
import 'common.dart';
import 'scope.dart';
import 'theme.dart';

/// Set up the cow and buffalo charts, and see or hand-correct every cell.
class ChartScreen extends StatefulWidget {
  const ChartScreen({super.key});

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  MilkType _type = MilkType.cow;
  final _f = <String, TextEditingController>{};
  ChartUnit _unit = ChartUnit.litre;
  List<String> _problems = const [];
  MilkType? _loadedFor;

  TextEditingController _c(String key) =>
      _f.putIfAbsent(key, TextEditingController.new);

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(RateChart chart) {
    _unit = chart.unit;
    _c('fatPrice').text = formatFixed(chart.fatPricePerKgMinor, 2);
    _c('snfPrice').text = formatFixed(chart.snfPricePerKgMinor, 2);
    _c('density').text = formatFixed(chart.kgPerLitreMilli, 3);
    _c('fatMin').text = formatPercent(chart.fatMin);
    _c('fatMax').text = formatPercent(chart.fatMax);
    _c('snfMin').text = formatPercent(chart.snfMin);
    _c('snfMax').text = formatPercent(chart.snfMax);
    _problems = const [];
  }

  Future<void> _save(RateChart current) async {
    int? p(String key, int decimals) => parseFixed(_c(key).text, decimals);
    final values = {
      'fatPrice': p('fatPrice', 2),
      'snfPrice': p('snfPrice', 2),
      'density': p('density', 3),
      'fatMin': p('fatMin', 1),
      'fatMax': p('fatMax', 1),
      'snfMin': p('snfMin', 1),
      'snfMax': p('snfMax', 1),
    };
    if (values.values.any((v) => v == null)) {
      setState(() => _problems = ['Every field needs a number.']);
      return;
    }
    final next = current.copyWith(
      unit: _unit,
      fatPricePerKgMinor: values['fatPrice'],
      snfPricePerKgMinor: values['snfPrice'],
      kgPerLitreMilli: values['density'],
      fatMin: values['fatMin'],
      fatMax: values['fatMax'],
      snfMin: values['snfMin'],
      snfMax: values['snfMax'],
    );
    setState(() => _problems = next.problems);
    if (next.problems.isNotEmpty) return;
    await BookScope.read(context).setChart(_type, next);
    if (mounted) showMessage(context, '${_type.label} chart saved.');
  }

  Widget _field(String key, String label, {String? helper}) => SizedBox(
    width: 190,
    child: TextField(
      key: Key('chart-$key'),
      controller: _c(key),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: decimalInput,
      decoration: InputDecoration(labelText: label, helperText: helper),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final chart = book.chartFor(_type);
    if (_loadedFor != _type) {
      _load(chart);
      _loadedFor = _type;
    }
    final t = Theme.of(context).textTheme;
    final cur = book.currency;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Frame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<MilkType>(
                segments: [
                  for (final m in MilkType.values)
                    ButtonSegment(value: m, label: Text('${m.label} milk')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 12),
              Text(
                'Two-axis pricing: rate per kg of milk = fat% × price of a kg '
                'of fat + SNF% × price of a kg of SNF. For a per-litre chart '
                'it is multiplied by kg per litre. For a fat-only chart, set '
                'the SNF price to 0. The starting numbers are examples only: '
                'enter the prices, ranges and minimums from the chart your '
                'union or buyer issued — check current rules.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<ChartUnit>(
                      initialValue: _unit,
                      decoration: const InputDecoration(labelText: 'Paid per'),
                      items: [
                        for (final u in ChartUnit.values)
                          DropdownMenuItem(value: u, child: Text(u.word)),
                      ],
                      onChanged: (u) => setState(() => _unit = u ?? _unit),
                    ),
                  ),
                  _field('fatPrice', 'Price per kg fat (${cur.symbol})'),
                  _field('snfPrice', 'Price per kg SNF (${cur.symbol})'),
                  if (_unit == ChartUnit.litre)
                    _field('density', 'kg per litre', helper: 'e.g. 1.030'),
                  _field('fatMin', 'Lowest fat %', helper: 'Below: refused'),
                  _field('fatMax', 'Highest fat %', helper: 'Above: capped'),
                  _field('snfMin', 'Lowest SNF %', helper: 'Below: refused'),
                  _field('snfMax', 'Highest SNF %', helper: 'Above: capped'),
                ],
              ),
              for (final p in _problems)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    p,
                    style: const TextStyle(color: AppTheme.debitInk),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('chart-save'),
                onPressed: () => _save(chart),
                icon: const Icon(Icons.save_outlined),
                label: Text('Save ${_type.label.toLowerCase()} chart'),
              ),
              const SizedBox(height: 24),
              Text(
                'Chart: ${cur.symbol} per ${chart.unit.word}',
                style: t.titleLarge,
              ),
              Text(
                'Rows are fat %, columns SNF %. Tap a cell to match your '
                'printed chart; hand-set cells are highlighted.'
                '${chart.overrides.isEmpty ? '' : ' ${chart.overrides.length} hand-set.'}',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        _Grid(
          chart: chart,
          currency: cur,
          onTap: (f, s) => _editCell(chart, f, s),
        ),
      ],
    );
  }

  Future<void> _editCell(RateChart chart, int fat, int snf) async {
    final store = BookScope.read(context);
    final cur = store.book.currency;
    final ctrl = TextEditingController(
      text: formatFixed(chart.cellRate(fat, snf), 2),
    );
    final result = await showDialog<(bool, int?)>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Fat ${formatPercent(fat)} · SNF ${formatPercent(snf)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Formula: ${formatMoney(chart.formulaRate(fat, snf), cur)} per '
              '${chart.unit.word}',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('cell-rate'),
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: decimalInput,
              decoration: InputDecoration(
                labelText: 'Rate per ${chart.unit.word} (${cur.symbol})',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, (true, null)),
            child: const Text('Use formula'),
          ),
          FilledButton(
            onPressed: () {
              final v = parseFixed(ctrl.text, 2);
              if (v != null) Navigator.pop(context, (true, v));
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    await store.setChart(_type, chart.withOverride(fat, snf, result.$2));
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.chart,
    required this.currency,
    required this.onTap,
  });

  final RateChart chart;
  final Currency currency;
  final void Function(int fat, int snf) onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const w = 64.0, h = 36.0;
    final head = Theme.of(context).textTheme.labelLarge;
    Widget cell(
      String text, {
      Color? bg,
      TextStyle? style,
      VoidCallback? tap,
    }) => InkWell(
      onTap: tap,
      child: Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: scheme.outlineVariant, width: 0.5),
        ),
        child: Text(text, style: style),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              cell('F \\ S', style: head, bg: scheme.surfaceContainerHigh),
              for (final s in chart.snfSteps)
                cell(
                  formatPercent(s),
                  style: head,
                  bg: scheme.surfaceContainerHigh,
                ),
            ],
          ),
          for (final f in chart.fatSteps)
            Row(
              children: [
                cell(
                  formatPercent(f),
                  style: head,
                  bg: scheme.surfaceContainerHigh,
                ),
                for (final s in chart.snfSteps)
                  cell(
                    formatMoney(chart.cellRate(f, s), currency, symbol: false),
                    bg: chart.overrides.containsKey(RateChart.cellKey(f, s))
                        ? scheme.tertiaryContainer
                        : null,
                    tap: () => onTap(f, s),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
