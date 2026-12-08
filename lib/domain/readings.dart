/// Parsing and printing the numbers a collection clerk types: litres or kg of
/// milk, and fat and SNF percentages.
///
/// They are held as fixed-point integers — fat and SNF in **tenths of a
/// percent** (4.5 % → 45), quantity in **thousandths** of a litre or kg
/// (12.35 L → 12350) — so a rate chart lookup is an exact integer key and no
/// reading is ever a binary fraction.
library;

/// Decimal places for fat and SNF readings (one, as on a milk analyser).
const int percentDecimals = 1;

/// Decimal places stored for milk quantity.
const int quantityDecimals = 3;

/// Parses `text` as a non-negative decimal with at most [decimals] places
/// and returns it scaled by 10^decimals. `null` for anything else.
///
/// Accepts a comma as decimal separator ("4,5"), because some phones' number
/// keypads offer only a comma.
int? parseFixed(String text, int decimals) {
  final t = text.trim().replaceAll(',', '.');
  final match = RegExp(r'^(\d{1,7})(?:\.(\d*))?$').firstMatch(t);
  if (match == null) return null;
  final frac = match.group(2) ?? '';
  if (frac.length > decimals) return null;
  final whole = int.parse(match.group(1)!);
  final fracValue = frac.isEmpty ? 0 : int.parse(frac.padRight(decimals, '0'));
  var scale = 1;
  for (var i = 0; i < decimals; i++) {
    scale *= 10;
  }
  return whole * scale + fracValue;
}

/// Prints a fixed-point value with exactly [shown] decimals (rounded half up
/// if [shown] < [decimals]).
String formatFixed(int value, int decimals, {int? shown}) {
  final places = shown ?? decimals;
  var v = value;
  var d = decimals;
  while (d > places) {
    v = v >= 0 ? (v + 5) ~/ 10 : -((-v + 5) ~/ 10);
    d--;
  }
  final negative = v < 0;
  final digits = v.abs().toString().padLeft(places + 1, '0');
  final whole = digits.substring(0, digits.length - places);
  final frac = digits.substring(digits.length - places);
  final body = places == 0 ? whole : '$whole.$frac';
  return negative ? '-$body' : body;
}

/// Fat or SNF in tenths → `4.5`.
String formatPercent(int tenths) => formatFixed(tenths, percentDecimals);

/// Quantity in thousandths → `12.35` (two decimals, as on a weigh slip).
String formatQuantity(int milli) =>
    formatFixed(milli, quantityDecimals, shown: 2);
