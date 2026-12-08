/// The rate chart: what one litre (or one kg) of milk is worth at a given fat
/// and SNF reading.
///
/// Built the way most cooperative and private collection charts are built in
/// India — the **two-axis** method: a price per kg of milk fat plus a price
/// per kg of solids-not-fat, so a litre is paid for the fat and the SNF it
/// actually contains. The formula fills every cell of the chart; any cell can
/// then be overridden so the screen matches the printed chart the union or
/// buyer issued, to the paisa.
///
/// A fat-only chart is the same thing with the SNF price set to zero.
library;

import 'money.dart';

/// Milk is priced on separate charts for cow and buffalo milk.
enum MilkType {
  cow('Cow'),
  buffalo('Buffalo');

  const MilkType(this.label);
  final String label;

  static MilkType fromName(String? name) =>
      MilkType.values.firstWhere((t) => t.name == name, orElse: () => cow);
}

/// Whether the chart prices a litre or a kilogram of milk.
enum ChartUnit {
  litre('L', 'litre'),
  kg('kg', 'kg');

  const ChartUnit(this.symbol, this.word);
  final String symbol;
  final String word;

  static ChartUnit fromName(String? name) =>
      ChartUnit.values.firstWhere((u) => u.name == name, orElse: () => litre);
}

/// Why a reading did or did not get a rate.
enum RateOutcome {
  /// Inside the chart: the cell's rate applies.
  ok,

  /// Above the chart's top fat or SNF: paid at the top row/column.
  capped,

  /// Fat below the chart's minimum: the milk is not bought on this chart.
  belowFat,

  /// SNF below the chart's minimum: the milk is not bought on this chart.
  belowSnf,
}

class RateLookup {
  const RateLookup(this.outcome, this.rateMinor, {this.fat, this.snf});

  final RateOutcome outcome;

  /// Rate per [ChartUnit] in minor units; `null` when the milk is refused.
  final int? rateMinor;

  /// The chart cell actually used (after capping), in tenths of a percent.
  final int? fat;
  final int? snf;

  bool get accepted => rateMinor != null;
}

class RateChart {
  const RateChart({
    required this.unit,
    required this.fatPricePerKgMinor,
    required this.snfPricePerKgMinor,
    required this.kgPerLitreMilli,
    required this.fatMin,
    required this.fatMax,
    required this.snfMin,
    required this.snfMax,
    this.overrides = const <String, int>{},
  });

  /// Example starting charts. Every number here is a placeholder to be
  /// replaced with the chart your union, society or buyer actually issued —
  /// rates and minimum standards change and differ by state.
  static const RateChart exampleCow = RateChart(
    unit: ChartUnit.litre,
    fatPricePerKgMinor: 34000, // 340.00 per kg fat
    snfPricePerKgMinor: 23000, // 230.00 per kg SNF
    kgPerLitreMilli: 1030,
    fatMin: 30,
    fatMax: 60,
    snfMin: 80,
    snfMax: 95,
  );

  static const RateChart exampleBuffalo = RateChart(
    unit: ChartUnit.litre,
    fatPricePerKgMinor: 34000,
    snfPricePerKgMinor: 23000,
    kgPerLitreMilli: 1032,
    fatMin: 50,
    fatMax: 100,
    snfMin: 85,
    snfMax: 100,
  );

  final ChartUnit unit;

  /// Price of one kg of milk fat, minor units.
  final int fatPricePerKgMinor;

  /// Price of one kg of solids-not-fat, minor units.
  final int snfPricePerKgMinor;

  /// Density used to turn a per-kg price into a per-litre rate, in
  /// thousandths (1030 = 1.030 kg per litre). Ignored for a per-kg chart.
  final int kgPerLitreMilli;

  /// Chart range, tenths of a percent, inclusive.
  final int fatMin;
  final int fatMax;
  final int snfMin;
  final int snfMax;

  /// Hand-set cells, keyed by [cellKey], rate per unit in minor units.
  final Map<String, int> overrides;

  static String cellKey(int fat, int snf) => '$fat:$snf';

  /// Problems that make the chart unusable, empty when it is fine.
  List<String> get problems => <String>[
    if (fatMin <= 0 || fatMax <= 0) 'Fat range must be above zero.',
    if (fatMin > fatMax) 'Lowest fat is above highest fat.',
    if (snfMin < 0 || snfMax < 0) 'SNF range cannot be negative.',
    if (snfMin > snfMax) 'Lowest SNF is above highest SNF.',
    if (fatMax > 150) 'Highest fat cannot be above 15.0%.',
    if (snfMax > 150) 'Highest SNF cannot be above 15.0%.',
    if (fatPricePerKgMinor < 0 || snfPricePerKgMinor < 0)
      'Prices cannot be negative.',
    if (fatPricePerKgMinor == 0 && snfPricePerKgMinor == 0)
      'Set a fat price, an SNF price, or both.',
    if (unit == ChartUnit.litre &&
        (kgPerLitreMilli < 900 || kgPerLitreMilli > 1100))
      'kg per litre should be between 0.900 and 1.100.',
  ];

  bool get isValid => problems.isEmpty;

  /// The formula rate for one cell, before any override.
  ///
  /// fat and snf are tenths of a percent, so the kg of fat in one kg of milk
  /// is fat / 1000. Rate per kg = (fat x fatPrice + snf x snfPrice) / 1000;
  /// per litre multiplies by kg-per-litre / 1000. Computed exactly in integers
  /// and rounded once, half up, to the paisa.
  int formulaRate(int fat, int snf) {
    final perKgTimes1000 = fat * fatPricePerKgMinor + snf * snfPricePerKgMinor;
    return unit == ChartUnit.kg
        ? divRoundHalfUp(perKgTimes1000, 1000)
        : divRoundHalfUp(perKgTimes1000 * kgPerLitreMilli, 1000000);
  }

  /// The rate in the chart cell, override first.
  int cellRate(int fat, int snf) =>
      overrides[cellKey(fat, snf)] ?? formulaRate(fat, snf);

  /// Looks a reading up in the chart.
  ///
  /// Below the minimum fat or SNF the chart has no rate and the milk is
  /// refused; above the maximum the top row or column applies.
  RateLookup lookup(int fat, int snf) {
    if (fat < fatMin) return const RateLookup(RateOutcome.belowFat, null);
    if (snf < snfMin) return const RateLookup(RateOutcome.belowSnf, null);
    final f = fat > fatMax ? fatMax : fat;
    final s = snf > snfMax ? snfMax : snf;
    final outcome = (f != fat || s != snf)
        ? RateOutcome.capped
        : RateOutcome.ok;
    return RateLookup(outcome, cellRate(f, s), fat: f, snf: s);
  }

  /// Every fat value in the chart, in tenths, ascending.
  List<int> get fatSteps => [for (var f = fatMin; f <= fatMax; f++) f];

  /// Every SNF value in the chart, in tenths, ascending.
  List<int> get snfSteps => [for (var s = snfMin; s <= snfMax; s++) s];

  RateChart copyWith({
    ChartUnit? unit,
    int? fatPricePerKgMinor,
    int? snfPricePerKgMinor,
    int? kgPerLitreMilli,
    int? fatMin,
    int? fatMax,
    int? snfMin,
    int? snfMax,
    Map<String, int>? overrides,
  }) => RateChart(
    unit: unit ?? this.unit,
    fatPricePerKgMinor: fatPricePerKgMinor ?? this.fatPricePerKgMinor,
    snfPricePerKgMinor: snfPricePerKgMinor ?? this.snfPricePerKgMinor,
    kgPerLitreMilli: kgPerLitreMilli ?? this.kgPerLitreMilli,
    fatMin: fatMin ?? this.fatMin,
    fatMax: fatMax ?? this.fatMax,
    snfMin: snfMin ?? this.snfMin,
    snfMax: snfMax ?? this.snfMax,
    overrides: overrides ?? this.overrides,
  );

  /// Sets one cell by hand, or clears the override when [rateMinor] is null.
  RateChart withOverride(int fat, int snf, int? rateMinor) {
    final next = Map<String, int>.of(overrides);
    final key = cellKey(fat, snf);
    if (rateMinor == null || rateMinor == formulaRate(fat, snf)) {
      next.remove(key);
    } else {
      next[key] = rateMinor;
    }
    return copyWith(overrides: next);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'unit': unit.name,
    'fatPricePerKgMinor': fatPricePerKgMinor,
    'snfPricePerKgMinor': snfPricePerKgMinor,
    'kgPerLitreMilli': kgPerLitreMilli,
    'fatMin': fatMin,
    'fatMax': fatMax,
    'snfMin': snfMin,
    'snfMax': snfMax,
    'overrides': overrides,
  };

  static RateChart fromJson(Object? json, RateChart fallback) {
    if (json is! Map) return fallback;
    int read(String key, int def) {
      final v = json[key];
      return v is int ? v : def;
    }

    final rawOverrides = json['overrides'];
    final overrides = <String, int>{};
    if (rawOverrides is Map) {
      rawOverrides.forEach((k, v) {
        if (k is String && v is int) overrides[k] = v;
      });
    }
    final chart = RateChart(
      unit: ChartUnit.fromName(json['unit'] as String?),
      fatPricePerKgMinor: read(
        'fatPricePerKgMinor',
        fallback.fatPricePerKgMinor,
      ),
      snfPricePerKgMinor: read(
        'snfPricePerKgMinor',
        fallback.snfPricePerKgMinor,
      ),
      kgPerLitreMilli: read('kgPerLitreMilli', fallback.kgPerLitreMilli),
      fatMin: read('fatMin', fallback.fatMin),
      fatMax: read('fatMax', fallback.fatMax),
      snfMin: read('snfMin', fallback.snfMin),
      snfMax: read('snfMax', fallback.snfMax),
      overrides: overrides,
    );
    return chart.isValid ? chart : fallback;
  }
}

/// The price of one delivery: quantity at the chart rate.
class PricedDelivery {
  const PricedDelivery(this.lookup, this.amountMinor);

  final RateLookup lookup;

  /// Amount payable in minor units; 0 when the milk is refused.
  final int amountMinor;
}

/// Prices [quantityMilli] (thousandths of the chart's unit) at the chart rate
/// for the reading. amount = quantity x rate, rounded once, half up.
PricedDelivery priceDelivery(
  RateChart chart, {
  required int quantityMilli,
  required int fat,
  required int snf,
}) {
  final lookup = chart.lookup(fat, snf);
  final rate = lookup.rateMinor;
  if (rate == null) return PricedDelivery(lookup, 0);
  return PricedDelivery(lookup, divRoundHalfUp(quantityMilli * rate, 1000));
}
