/// Converts Western and Arabic-Indic numbers into masculine nominative MSA words
/// before diacritization, matching `tiny_voca_ar/numbers.py`.
library;

const _ones = [
  'صفر',
  'واحد',
  'اثنان',
  'ثلاثة',
  'أربعة',
  'خمسة',
  'ستة',
  'سبعة',
  'ثمانية',
  'تسعة',
];

const _teens = [
  'عشرة',
  'أحد عشر',
  'اثنا عشر',
  'ثلاثة عشر',
  'أربعة عشر',
  'خمسة عشر',
  'ستة عشر',
  'سبعة عشر',
  'ثمانية عشر',
  'تسعة عشر',
];

const _tens = [
  '',
  '',
  'عشرون',
  'ثلاثون',
  'أربعون',
  'خمسون',
  'ستون',
  'سبعون',
  'ثمانون',
  'تسعون',
];

const _hundreds = [
  '',
  'مائة',
  'مئتان',
  'ثلاثمائة',
  'أربعمائة',
  'خمسمائة',
  'ستمائة',
  'سبعمائة',
  'ثمانمائة',
  'تسعمائة',
];

const _scales = [
  (1000000000, 'مليار', 'ملياران', 'مليارات'),
  (1000000, 'مليون', 'مليونان', 'ملايين'),
  (1000, 'ألف', 'ألفان', 'آلاف'),
];

const _indicMap = {
  '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
  '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
  '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
  '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
};

final _numberRegex = RegExp(
  r'(-?)(\d{1,3}(?:[,٬]\d{3})+|\d+)(?:[.٫](\d+))?(\s*[%٪])?',
);

String _translateIndic(String text) {
  final buf = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    buf.write(_indicMap[ch] ?? ch);
  }
  return buf.toString();
}

String _below1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100;
  final rest = n % 100;
  if (h > 0) parts.add(_hundreds[h]);
  if (rest > 0) {
    if (rest < 10) {
      parts.add(_ones[rest]);
    } else if (rest < 20) {
      parts.add(_teens[rest - 10]);
    } else {
      final t = rest ~/ 10;
      final o = rest % 10;
      parts.add(o > 0 ? '${_ones[o]} و${_tens[t]}' : _tens[t]);
    }
  }
  return parts.join(' و');
}

String numberWords(int n) {
  if (n == 0) return _ones[0];
  if (n >= 1000000000000) {
    return n
        .toString()
        .split('')
        .map((d) => _ones[int.parse(d)])
        .join(' ');
  }
  var rem = n;
  final parts = <String>[];
  for (final (value, one, two, few) in _scales) {
    final k = rem ~/ value;
    rem = rem % value;
    if (k == 0) continue;
    if (k == 1) {
      parts.add(one);
    } else if (k == 2) {
      parts.add(two);
    } else if (k <= 10) {
      parts.add('${_below1000(k)} $few');
    } else {
      parts.add('${_below1000(k)} $one');
    }
  }
  if (rem > 0) parts.add(_below1000(rem));
  return parts.join(' و');
}

String expandNumbers(String text) {
  final normalized = _translateIndic(text);
  final replaced = normalized.replaceAllMapped(_numberRegex, (m) {
    final sign = m.group(1) ?? '';
    final whole = (m.group(2) ?? '').replaceAll(RegExp(r'[,٬]'), '');
    final frac = m.group(3);
    final pct = m.group(4);

    var out = numberWords(int.parse(whole));
    if (frac != null && frac.isNotEmpty) {
      final fracWords = !frac.startsWith('0')
          ? numberWords(int.parse(frac))
          : frac.split('').map((d) => _ones[int.parse(d)]).join(' ');
      out += ' فاصلة $fracWords';
    }
    if (sign.isNotEmpty) out = 'سالب $out';
    if (pct != null && pct.isNotEmpty) out += ' في المائة';
    return ' $out ';
  });
  return replaced.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
}
