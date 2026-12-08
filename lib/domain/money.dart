/// Money for the payout book.
///
/// Every amount is a whole number of **minor units** in an `int` — paise for
/// rupees, centavos for pesos — so adding up a month of shifts for a hundred
/// farmers can never drift by a fraction of a paise.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// How digits left of the decimal point are grouped.
enum DigitGrouping {
  /// `12,34,567`
  indian,

  /// `1,234,567`
  western,
}

/// The two currencies the book supports. Both have 100 minor units.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  static Currency fromCode(String? code) =>
      Currency.values.firstWhere((c) => c.code == code, orElse: () => inr);
}

/// Groups a string of plain digits.
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  if (grouping == DigitGrouping.western) return _groupFromRight(digits, 3);
  final last3 = digits.substring(digits.length - 3);
  return '${_groupFromRight(digits.substring(0, digits.length - 3), 2)},$last3';
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  for (var end = digits.length; end > 0; end -= size) {
    out.insert(0, digits.substring(end - size < 0 ? 0 : end - size, end));
  }
  return out.join(',');
}

/// `123456` paise → `₹1,234.56`; negatives get a leading minus.
String formatMoney(int minor, Currency currency, {bool symbol = true}) {
  final negative = minor < 0;
  final abs = minor.abs();
  final major = groupDigits('${abs ~/ 100}', currency.grouping);
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}${symbol ? currency.symbol : ''}$major.$cents';
}

/// Integer division rounded half up, for non-negative numerators.
///
/// The one rounding rule in the book: every rate and every amount is computed
/// exactly in integers and rounded once, here.
int divRoundHalfUp(int numerator, int denominator) {
  assert(denominator > 0, 'denominator must be positive');
  if (numerator < 0) return -divRoundHalfUp(-numerator, denominator);
  return (numerator + denominator ~/ 2) ~/ denominator;
}
