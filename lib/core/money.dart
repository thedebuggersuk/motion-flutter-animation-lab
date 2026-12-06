/// Integer-pence GBP formatting. All prices in MOTION are simulated.
String formatGbp(int pence, {bool showPence = true}) {
  final negative = pence < 0;
  final abs = pence.abs();
  final pounds = abs ~/ 100;
  final p = abs % 100;
  final grouped = _group(pounds);
  final body = showPence ? '$grouped.${p.toString().padLeft(2, '0')}' : grouped;
  return '${negative ? '-' : ''}£$body';
}

String _group(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// UK VAT contained in a VAT-inclusive total at 20%, rounded half-up.
int vatIncluded(int grossPence) => (grossPence / 6).round();
