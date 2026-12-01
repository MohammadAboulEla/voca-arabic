/// Buckwalter transliteration and CATT TashkeelTokenizer,
/// matching `catt_tashkeel/bw2ar.py`, `utils.py`, and `tokenizer.py`.
library;

const Map<String, String> _buck2Uni = {
  "'": '\u0621', // hamza-on-the-line
  '|': '\u0622', // madda
  '>': '\u0623', // hamza-on-alif
  '&': '\u0624', // hamza-on-waw
  '<': '\u0625', // hamza-under-alif
  '}': '\u0626', // hamza-on-yaa
  'A': '\u0627', // bare alif
  'b': '\u0628', // baa
  'p': '\u0629', // taa marbuta
  't': '\u062A', // taa
  'v': '\u062B', // thaa
  'j': '\u062C', // jiim
  'H': '\u062D', // Haa
  'x': '\u062E', // khaa
  'd': '\u062F', // daal
  '*': '\u0630', // dhaal
  'r': '\u0631', // raa
  'z': '\u0632', // zaay
  's': '\u0633', // siin
  r'$': '\u0634', // shiin
  'S': '\u0635', // Saad
  'D': '\u0636', // Daad
  'T': '\u0637', // Taa
  'Z': '\u0638', // Zaa
  'E': '\u0639', // ayn
  'g': '\u063A', // ghayn
  '_': '\u0640', // tatweel
  'f': '\u0641', // faa
  'q': '\u0642', // qaaf
  'k': '\u0643', // kaaf
  'l': '\u0644', // laam
  'm': '\u0645', // miim
  'n': '\u0646', // nuun
  'h': '\u0647', // haa
  'w': '\u0648', // waaw
  'Y': '\u0649', // alif maqsura
  'y': '\u064A', // yaa
  'F': '\u064B', // fathatan
  'N': '\u064C', // dammatan
  'K': '\u064D', // kasratan
  'a': '\u064E', // fatha
  'u': '\u064F', // damma
  'i': '\u0650', // kasra
  '~': '\u0651', // shadda
  'o': '\u0652', // sukun
  '`': '\u0670', // dagger alif
  '{': '\u0671', // wasla
};

final Map<String, String> _uni2Buck = () {
  final m = <String, String>{};
  for (final e in _buck2Uni.entries) {
    m[e.value] = e.key;
  }
  m['\ufefb'] = 'lA';
  m['\ufef7'] = 'l>';
  m['\ufef5'] = 'l|';
  m['\ufef9'] = 'l<';
  return m;
}();

final RegExp _harakatPat = RegExp(
  '[\u064b\u064c\u064d\u064e\u064f\u0650\u0652\u0651]',
);

String stripTashkeel(String text) {
  return text
      .replaceAll(_harakatPat, '')
      .replaceAll('\u064e', '')
      .replaceAll('\u0671', '');
}

String removeNonArabic(String text) {
  var s = stripTashkeel(text).replaceAll('\u0640', '');
  s = s.replaceAll(RegExp(r'[^\u0621-\u063A\u0641-\u064A ]'), ' ');
  return s.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).join(' ');
}

String transliterateWord(String word, {required bool ar2bw}) {
  final map = ar2bw ? _uni2Buck : _buck2Uni;
  final buf = StringBuffer();
  for (var i = 0; i < word.length; i++) {
    final ch = word[i];
    buf.write(map[ch] ?? ch);
  }
  return buf.toString();
}

String transliterateText(String text, {required bool ar2bw}) {
  return text
      .split(' ')
      .map((w) => transliterateWord(w, ar2bw: ar2bw))
      .join(' ');
}

class TashkeelTokenizer {
  static const noTashkeelTag = '<NT>';

  static const List<String> letters = [
    '<PAD>', '<BOS>', '<EOS>',
    ' ', r'$', '&', "'", '*', '<', '>', 'A', 'D', 'E', 'H', 'S', 'T', 'Y', 'Z',
    'b', 'd', 'f', 'g', 'h', 'j', 'k', 'l', 'm', 'n', 'p', 'q', 'r', 's', 't',
    'v', 'w', 'x', 'y', 'z', '|', '}',
    '<MASK>',
  ];

  static const List<String> tashkeelList = [
    '<PAD>', '<BOS>', '<EOS>',
    '<NT>', '<SD>', '<SDD>', '<SF>', '<SFF>', '<SK>', '<SKK>',
    'F', 'K', 'N', 'a', 'i', 'o', 'u', '~',
  ];

  static const Map<String, String> _inverseTags = {
    '~a': '<SF>',
    '~u': '<SD>',
    '~i': '<SK>',
    '~F': '<SFF>',
    '~N': '<SDD>',
    '~K': '<SKK>',
  };

  static final Map<String, String> _tags = {
    for (final e in _inverseTags.entries) e.value: e.key,
  };

  static final Set<String> _tashkeelSet = tashkeelList.toSet();
  static const List<String> _shaddahLast = ['a~', 'u~', 'i~', 'F~', 'N~', 'K~'];
  static const List<String> _shaddahFirst = ['~a', '~u', '~i', '~F', '~N', '~K'];
  static const List<String> _tashkeelChars = ['F', 'N', 'K', 'a', 'u', 'i', '~', 'o'];

  final Map<String, int> lettersMap = {
    for (var i = 0; i < letters.length; i++) letters[i]: i,
  };

  final Map<String, int> tashkeelMap = {
    for (var i = 0; i < tashkeelList.length; i++) tashkeelList[i]: i,
  };

  String cleanText(String text) {
    var s = text.replaceAll('\u0640', '').replaceAll('ٱ', 'ا');
    s = s.replaceAll(
      RegExp(r'[^\u0621-\u063A\u0640-\u0652\u0670\u0671\ufefb\ufef7\ufef5\ufef9 ]'),
      ' ',
    );
    return s.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).join(' ');
  }

  String _unifyShaddahPosition(String text) {
    var s = text;
    for (var i = 0; i < _shaddahFirst.length; i++) {
      s = s.replaceAll(_shaddahLast[i], _shaddahFirst[i]);
    }
    return s;
  }

  List<(String, String)> splitTashkeelFromText(String input) {
    var s = cleanText(input);
    s = transliterateText(s, ar2bw: true).replaceAll('`', '');
    s = _unifyShaddahPosition(s);
    for (final ch in _tashkeelChars) {
      s = s.replaceAll('$ch$ch', ch);
    }

    final pairs = <(String, String)>[];
    for (var i = 0; i < s.length; i++) {
      final cur = s[i];
      if (i < s.length - 1 && !_tashkeelSet.contains(cur) && _tashkeelSet.contains(s[i + 1])) {
        if (s[i + 1] == '~') {
          if (i + 2 < s.length && _inverseTags.containsKey('~${s[i + 2]}')) {
            pairs.add((cur, _inverseTags['~${s[i + 2]}']!));
          } else {
            pairs.add((cur, '~'));
          }
        } else {
          pairs.add((cur, s[i + 1]));
        }
      } else if (!_tashkeelSet.contains(cur)) {
        pairs.add((cur, noTashkeelTag));
      }
    }

    return [('<BOS>', '<BOS>'), ...pairs, ('<EOS>', '<EOS>')];
  }

  List<int> encode(String text) {
    final pairs = splitTashkeelFromText(text);
    return pairs.map((p) => lettersMap[p.$1] ?? lettersMap[' ']!).toList();
  }

  String decode(List<int> inputIds, List<int> targetIds, {String? userInput}) {
    final decodedLetters = inputIds
        .map((i) => letters[i])
        .where((c) => c != '<BOS>' && c != '<EOS>' && c != '<PAD>')
        .toList();

    final rawTashkeel = targetIds.map((i) => tashkeelList[i]).toList();
    final filtered = <String>[];
    for (var i = 0; i < rawTashkeel.length; i++) {
      var t = rawTashkeel[i];
      if (i != 0 && t == '<BOS>') t = noTashkeelTag;
      if (i != rawTashkeel.length - 1 && t == '<EOS>') t = noTashkeelTag;
      if (t != '<BOS>' && t != '<EOS>' && t != '<PAD>') {
        filtered.add(t);
      }
    }

    List<(String, String)>? userPairs;
    if (userInput != null) {
      final pairs = splitTashkeelFromText(userInput)
          .where((p) => p.$1 != '<BOS>' && p.$1 != '<EOS>')
          .toList();
      if (pairs.length == decodedLetters.length) {
        userPairs = pairs;
      }
    }

    final n = decodedLetters.length < filtered.length ? decodedLetters.length : filtered.length;
    final buf = StringBuffer();
    for (var i = 0; i < n; i++) {
      buf.write(decodedLetters[i]);
      var t = filtered[i];
      if (userPairs != null &&
          decodedLetters[i] != ' ' &&
          userPairs[i].$2 != noTashkeelTag) {
        t = userPairs[i].$2;
      }
      if (_tags.containsKey(t)) {
        buf.write(_tags[t]);
      } else if (t != noTashkeelTag) {
        buf.write(t);
      }
    }
    return transliterateText(buf.toString(), ar2bw: false);
  }
}
