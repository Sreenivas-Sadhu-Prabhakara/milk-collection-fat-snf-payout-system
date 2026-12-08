import 'package:flutter_test/flutter_test.dart';
import 'package:milk_collection/domain/rate_chart.dart';

void main() {
  const perKg = RateChart(
    unit: ChartUnit.kg,
    fatPricePerKgMinor: 34000, // 340.00 per kg fat
    snfPricePerKgMinor: 23000, // 230.00 per kg SNF
    kgPerLitreMilli: 1030,
    fatMin: 30,
    fatMax: 60,
    snfMin: 80,
    snfMax: 95,
  );
  final perLitre = perKg.copyWith(unit: ChartUnit.litre);

  group('two-axis formula', () {
    test('per kg: fat% x fat price + SNF% x SNF price', () {
      // 0.035 x 340 + 0.085 x 230 = 11.90 + 19.55 = 31.45
      expect(perKg.formulaRate(35, 85), 3145);
      // 0.045 x 340 + 0.090 x 230 = 15.30 + 20.70 = 36.00
      expect(perKg.formulaRate(45, 90), 3600);
    });

    test('per litre multiplies by kg per litre and rounds once', () {
      // 31.45 x 1.030 = 32.3935 -> 32.39
      expect(perLitre.formulaRate(35, 85), 3239);
      // 36.00 x 1.030 = 37.08
      expect(perLitre.formulaRate(45, 90), 3708);
    });

    test('rounding is half up at the paisa', () {
      const chart = RateChart(
        unit: ChartUnit.kg,
        fatPricePerKgMinor: 5,
        snfPricePerKgMinor: 0,
        kgPerLitreMilli: 1000,
        fatMin: 1,
        fatMax: 150,
        snfMin: 0,
        snfMax: 150,
      );
      expect(chart.formulaRate(100, 0), 1); // 500/1000 = 0.5 -> 1
      expect(chart.formulaRate(99, 0), 0); // 0.495 -> 0
    });

    test('fat-only chart is an SNF price of zero', () {
      final fatOnly = perKg.copyWith(snfPricePerKgMinor: 0);
      expect(fatOnly.formulaRate(40, 80), 1360);
      expect(fatOnly.formulaRate(40, 95), 1360);
    });

    test('higher fat or SNF never pays less', () {
      for (final f in perLitre.fatSteps) {
        for (final s in perLitre.snfSteps) {
          if (f < perLitre.fatMax) {
            expect(
              perLitre.cellRate(f + 1, s),
              greaterThanOrEqualTo(perLitre.cellRate(f, s)),
            );
          }
          if (s < perLitre.snfMax) {
            expect(
              perLitre.cellRate(f, s + 1),
              greaterThanOrEqualTo(perLitre.cellRate(f, s)),
            );
          }
        }
      }
    });
  });

  group('lookup', () {
    test('inside the chart', () {
      final r = perLitre.lookup(35, 85);
      expect(r.outcome, RateOutcome.ok);
      expect(r.rateMinor, 3239);
      expect(r.accepted, isTrue);
    });

    test('below minimum fat or SNF is refused', () {
      expect(perLitre.lookup(29, 85).outcome, RateOutcome.belowFat);
      expect(perLitre.lookup(29, 85).rateMinor, isNull);
      expect(perLitre.lookup(35, 79).outcome, RateOutcome.belowSnf);
      expect(perLitre.lookup(35, 79).accepted, isFalse);
    });

    test('above the top is capped at the top row and column', () {
      final r = perLitre.lookup(72, 99);
      expect(r.outcome, RateOutcome.capped);
      expect(r.fat, 60);
      expect(r.snf, 95);
      expect(r.rateMinor, perLitre.formulaRate(60, 95));
    });

    test('chart edges are inside', () {
      expect(perLitre.lookup(30, 80).outcome, RateOutcome.ok);
      expect(perLitre.lookup(60, 95).outcome, RateOutcome.ok);
    });
  });

  group('overrides', () {
    test('a hand-set cell beats the formula and can be cleared', () {
      final chart = perLitre.withOverride(35, 85, 3300);
      expect(chart.lookup(35, 85).rateMinor, 3300);
      expect(chart.lookup(35, 86).rateMinor, perLitre.formulaRate(35, 86));
      expect(chart.withOverride(35, 85, null).overrides, isEmpty);
    });

    test('setting a cell to its formula value stores nothing', () {
      expect(perLitre.withOverride(35, 85, 3239).overrides, isEmpty);
    });

    test('overrides survive a JSON round trip', () {
      final chart = perLitre.withOverride(40, 85, 3500);
      final back = RateChart.fromJson(chart.toJson(), RateChart.exampleCow);
      expect(back.lookup(40, 85).rateMinor, 3500);
      expect(back.unit, ChartUnit.litre);
      expect(back.kgPerLitreMilli, 1030);
    });
  });

  test('invalid charts are reported and not loaded', () {
    expect(perKg.isValid, isTrue);
    expect(perKg.copyWith(fatMin: 70).problems, isNotEmpty);
    expect(
      perKg.copyWith(fatPricePerKgMinor: 0, snfPricePerKgMinor: 0).isValid,
      isFalse,
    );
    expect(perLitre.copyWith(kgPerLitreMilli: 2000).isValid, isFalse);
    final bad = perKg.copyWith(snfMin: 99).toJson();
    expect(
      RateChart.fromJson(bad, RateChart.exampleCow),
      same(RateChart.exampleCow),
    );
  });

  group('priceDelivery', () {
    test('quantity x rate, rounded once', () {
      // 12.35 L x 32.39 = 400.0165 -> 400.02
      final p = priceDelivery(perLitre, quantityMilli: 12350, fat: 35, snf: 85);
      expect(p.amountMinor, 40002);
      expect(p.lookup.rateMinor, 3239);
    });

    test('refused milk is worth nothing', () {
      final p = priceDelivery(perLitre, quantityMilli: 10000, fat: 25, snf: 85);
      expect(p.amountMinor, 0);
      expect(p.lookup.outcome, RateOutcome.belowFat);
    });
  });
}
