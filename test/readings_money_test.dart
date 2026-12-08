import 'package:flutter_test/flutter_test.dart';
import 'package:milk_collection/domain/money.dart';
import 'package:milk_collection/domain/readings.dart';

void main() {
  group('parseFixed', () {
    final cases = <(String, int, int?)>[
      ('4.5', 1, 45),
      ('4', 1, 40),
      ('4.', 1, 40),
      (' 8,5 ', 1, 85),
      ('12.35', 3, 12350),
      ('0.005', 3, 5),
      ('10', 3, 10000),
      ('4.55', 1, null), // more places than the analyser shows
      ('-4.5', 1, null),
      ('', 1, null),
      ('abc', 1, null),
      ('1.2.3', 3, null),
      ('.5', 1, null),
    ];
    for (final (text, decimals, expected) in cases) {
      test('"$text" @$decimals -> $expected', () {
        expect(parseFixed(text, decimals), expected);
      });
    }
  });

  test('formatFixed pads and rounds half up when showing fewer places', () {
    expect(formatPercent(45), '4.5');
    expect(formatPercent(5), '0.5');
    expect(formatQuantity(12350), '12.35');
    expect(formatQuantity(12345), '12.35');
    expect(formatQuantity(12344), '12.34');
    expect(formatQuantity(5), '0.01');
    expect(formatFixed(-125, 2), '-1.25');
  });

  test('money formats Indian and western grouping in minor units', () {
    expect(formatMoney(12345678, Currency.inr), '₹1,23,456.78');
    expect(formatMoney(12345678, Currency.php), '₱123,456.78');
    expect(formatMoney(5, Currency.inr), '₹0.05');
    expect(formatMoney(-150000, Currency.inr), '-₹1,500.00');
    expect(formatMoney(100, Currency.inr, symbol: false), '1.00');
  });

  test('divRoundHalfUp rounds exactly once, half away from zero', () {
    expect(divRoundHalfUp(5, 10), 1);
    expect(divRoundHalfUp(4, 10), 0);
    expect(divRoundHalfUp(15, 10), 2);
    expect(divRoundHalfUp(-15, 10), -2);
  });
}
