/// Rule-based Modern Standard Arabic G2P, syllable-weight stress, and
/// token ID mapping, matching `tiny_voca_ar/arabic_frontend.py` & `text.py`.
library;

const _fatha = 'َ';
const _damma = 'ُ';
const _kasra = 'ِ';
const _sukun = 'ْ';
const _shadda = 'ّ';
const _fathatan = 'ً';
const _dammatan = 'ٌ';
const _kasratan = 'ٍ';
const _dagger = 'ٰ';

const _marks = {
  _fatha, _damma, _kasra, _sukun, _shadda,
  _fathatan, _dammatan, _kasratan, _dagger,
};

const _shortVowels = {_fatha: 'a', _damma: 'u', _kasra: 'i'};
const _tanweenVowels = {_fathatan: 'a', _dammatan: 'u', _kasratan: 'i'};

const _cons = {
  'ء': 'ʔ', 'أ': 'ʔ', 'إ': 'ʔ', 'ؤ': 'ʔ', 'ئ': 'ʔ',
  'ب': 'b', 'ت': 't', 'ث': 'θ', 'ج': 'dʒ', 'ح': 'ħ',
  'خ': 'x', 'د': 'd', 'ذ': 'ð', 'ر': 'r', 'ز': 'z',
  'س': 's', 'ش': 'ʃ', 'ص': 'sˤ', 'ض': 'dˤ', 'ط': 'tˤ',
  'ظ': 'ðˤ', 'ع': 'ʕ', 'غ': 'ɣ', 'ف': 'f', 'ق': 'q',
  'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n', 'ه': 'h',
  'و': 'w', 'ي': 'j', 'ة': 't',
};

const _sun = {'ت', 'ث', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص', 'ض', 'ط', 'ظ', 'ل', 'ن'};
const _emphatic = {'sˤ', 'dˤ', 'tˤ', 'ðˤ', 'q', 'lˤ'};
const _backingBefore = {'x', 'ɣ', 'r'};
const _vowels = {'a', 'i', 'u', 'aː', 'iː', 'uː', 'ɑ', 'ɑː'};
const _longVowels = {'aː', 'iː', 'uː', 'ɑː'};
const _longToShort = {'aː': 'a', 'iː': 'i', 'uː': 'u', 'ɑː': 'ɑ'};
const _pausePunct = '،,.؟?!:;؛…';

const Map<String, String> _lexicon = {
  'هذا': 'haːðaː', 'هذه': 'haːðihi', 'هذان': 'haːðaːni', 'هذين': 'haːðajni',
  'هؤلاء': 'haːʔulaːʔi', 'ذلك': 'ðaːlika', 'ذلكم': 'ðaːlikum', 'تلك': 'tilka',
  'لكن': 'laːkin', 'لكنه': 'laːkinnahu', 'لكنها': 'laːkinnahaː',
  'لكنني': 'laːkinnaniː', 'لكني': 'laːkinniː', 'أولئك': 'ʔulaːʔika',
  'هكذا': 'haːkaðaː', 'الله': 'ʔallˤaːh', 'والله': 'wallˤaːhi',
  'بالله': 'billaːhi', 'لله': 'lillaːhi', 'الرحمن': 'ʔarraħmaːn',
  'إله': 'ʔilaːh', 'طه': 'tˤaːhaː', 'داود': 'daːwuːd', 'عمرو': 'ʕamr',
  'مئة': 'miʔa', 'مائة': 'miʔa',
};

const String _pad = '<pad>';
const String _bos = '<bos>';
const String _eos = '<eos>';
const String _sp = '<sp>';
const String _unk = '<unk>';

const List<String> _punctuation = [',', '.', '?', '!', ';', ':', '…'];
const Map<String, String> _punctMap = {
  '،': ',', ',': ',', '.': '.', '؟': '?', '?': '?',
  '!': '!', '؛': ';', ';': ';', ':': ':', '…': '…',
};

final List<String> _symbols = [
  _pad, _bos, _eos, _sp, _unk,
  ..._punctuation,
  ...((_cons.values.toSet()..add('lˤ')).toList()..sort()),
  'a', 'i', 'u', 'aː', 'iː', 'uː', 'ɑ', 'ɑː',
];

final Map<String, int> symbolToId = {
  for (var i = 0; i < _symbols.length; i++) _symbols[i]: i,
};

final Set<String> _phoneSet = _symbols.sublist(5 + _punctuation.length).toSet();

class NothingToPronounce implements Exception {
  final String message;
  NothingToPronounce(this.message);
  @override
  String toString() => message;
}

class Phonemized {
  final List<String> symbols;
  final List<int> ids;
  final List<int> stress;
  final List<String> diacritized;

  const Phonemized({
    required this.symbols,
    required this.ids,
    required this.stress,
    required this.diacritized,
  });

  int get length => ids.length;
}

class _Phone {
  final String p;
  final int word;
  final int stress;
  _Phone(this.p, this.word, [this.stress = 0]);
}

String _normalize(String text) {
  var s = text.replaceAll('ـ', '');
  s = s.replaceAll(RegExp('["\'«»“”()\\[\\]{}<>*_~`]'), ' ');
  s = s.replaceAll(RegExp(r'\s*-\s*'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<(String, String)> splitPhrases(String text) {
  final norm = _normalize(text);
  if (norm.isEmpty) return [];
  final re = RegExp('([${RegExp.escape(_pausePunct)}]+)');
  final out = <(String, String)>[];
  var last = 0;
  final matches = re.allMatches(norm).toList();
  for (final m in matches) {
    final ph = norm.substring(last, m.start).trim();
    final pu = m.group(1)![0];
    if (ph.isNotEmpty) {
      out.add((ph, pu));
    } else if (out.isNotEmpty && out.last.$2.isEmpty) {
      out[out.length - 1] = (out.last.$1, pu);
    }
    last = m.end;
  }
  if (last < norm.length) {
    final ph = norm.substring(last).trim();
    if (ph.isNotEmpty) out.add((ph, ''));
  }
  return out;
}

List<(String, Set<String>)> _letters(String word) {
  final out = <(String, Set<String>)>[];
  for (var i = 0; i < word.length; i++) {
    final ch = word[i];
    if (_marks.contains(ch) && out.isNotEmpty) {
      out.last.$2.add(ch);
    } else if ((ch.codeUnitAt(0) >= 0x0621 && ch.codeUnitAt(0) <= 0x064A) || ch == 'ٱ') {
      out.add((ch, <String>{}));
    }
  }
  return out;
}

String _stripMarks(String s) {
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (!_marks.contains(s[i])) buf.write(s[i]);
  }
  return buf.toString();
}

final _lexPhoneRe = RegExp(r'dʒ|sˤ|dˤ|tˤ|ðˤ|lˤ|[a-zʔʕħθðʃɣχ]ː?');

(List<(String, bool)>, bool) _wordPhones(
  String word,
  bool firstInPhrase,
  bool lastInPhrase,
) {
  final bare = _stripMarks(word);
  if (_lexicon.containsKey(bare)) {
    final lex = _lexicon[bare]!;
    var seq = _lexPhoneRe.allMatches(lex).map((m) => m.group(0)!).toList();
    if (bare.startsWith('ال') && !firstInPhrase && seq.length >= 2) {
      seq = seq.sublist(2);
    }
    if (!lastInPhrase && 'aiu'.contains(lex[lex.length - 1]) && seq.length > 1) {
      return (
        [for (var i = 0; i < seq.length; i++) (seq[i], i == seq.length - 1)],
        bare.startsWith('ال'),
      );
    }
    return ([for (final s in seq) (s, false)], bare.startsWith('ال'));
  }

  final L = _letters(word);
  if (L.isEmpty) return ([], false);

  final out = <(String, bool)>[];
  var wasl = false;
  var i = 0;
  final pro = <(String, Set<String>)>[];
  if (i < L.length - 2 && 'وفبك'.contains(L[i].$1) && L[i + 1].$1 == 'ا' && L[i + 2].$1 == 'ل') {
    pro.add(L[i]);
    i += 1;
  }

  var artL = false;
  if (i == 0 && L.length > 2 && L[0].$1 == 'ل' && L[1].$1 == 'ل' && !L[0].$2.contains(_sukun)) {
    out.addAll([('l', false), ('i', false)]);
    i = 1;
    artL = true;
  }

  for (final (c, m) in pro) {
    final shortHit = m.intersection(_shortVowels.keys.toSet());
    final mark = shortHit.isNotEmpty ? shortHit.first : (c != 'ب' ? _fatha : _kasra);
    out.add((_cons[c]!, false));
    out.add((_shortVowels[mark] ?? 'a', false));
  }

  if (!artL && i < L.length - 1 && (L[i].$1 == 'ا' || L[i].$1 == 'ٱ') && L[i + 1].$1 == 'ل') {
    final nxt = i + 2 < L.length ? L[i + 2].$1 : '';
    if (pro.isEmpty) {
      wasl = true;
      if (firstInPhrase) out.addAll([('ʔ', false), ('a', false)]);
    }
    i += 1;
    if (_sun.contains(nxt)) {
      i += 1;
      if (i < L.length && L[i].$1 != 'ل' && !L[i].$2.contains(_shadda)) {
        L[i].$2.add(_shadda);
      }
    } else {
      out.add(('l', false));
      i += 1;
    }
  } else if (artL) {
    i = 1;
    final nxt = L.length > 2 ? L[2].$1 : '';
    if (_sun.contains(nxt) && nxt != 'ل') {
      i = 2;
      if (!L[2].$2.contains(_shadda)) L[2].$2.add(_shadda);
    } else {
      out.add(('l', false));
      i = 2;
    }
  } else if (i == 0 && (L[0].$1 == 'ا' || L[0].$1 == 'ٱ')) {
    wasl = true;
    final shortHit = L[0].$2.intersection(_shortVowels.keys.toSet());
    final v = _shortVowels[shortHit.isNotEmpty ? shortHit.first : _kasra] ?? 'i';
    if (firstInPhrase) out.addAll([('ʔ', false), (v, false)]);
    i = 1;
  }

  final n = L.length;
  while (i < n) {
    final (c, rawM) = L[i];
    var m = rawM;
    final last = i == n - 1;
    final nxt = i + 1 < n ? L[i + 1] : null;
    final prevV = out.isNotEmpty ? out.last.$1 : '';

    if (c == 'ا') {
      if (prevV == 'a' || prevV == 'ɑ') {
        out[out.length - 1] = ('aː', false);
      } else if (i == n - 1 && L.length > 1 && L[i - 1].$1 == 'و') {
        // silent alif after plural waw
      } else if (i > 0 && L[i - 1].$2.contains(_fathatan)) {
        // silent alif after fathatan
      } else {
        out.add(('aː', false));
      }
      i += 1;
      continue;
    }
    if (c == 'آ') {
      out.addAll([('ʔ', false), ('aː', false)]);
      i += 1;
      continue;
    }
    if (c == 'ى') {
      if (prevV == 'a' || prevV == 'ɑ' || prevV.isEmpty) {
        if (out.isNotEmpty) {
          out[out.length - 1] = ('aː', false);
        } else {
          out.add(('aː', false));
        }
      } else if (prevV == 'i') {
        out[out.length - 1] = ('iː', false);
      } else {
        out.add(('aː', false));
      }
      i += 1;
      continue;
    }
    if ((c == 'و' || c == 'ي') &&
        m.intersection({..._shortVowels.keys, ..._tanweenVowels.keys, _shadda}).isEmpty) {
      final (shortC, longC) = c == 'و' ? ('u', 'uː') : ('i', 'iː');
      if (prevV == shortC) {
        out[out.length - 1] = (longC, false);
        i += 1;
        continue;
      }
      if ((prevV == 'a' || prevV == 'ɑ') && m.contains(_sukun)) {
        out.add((_cons[c]!, false));
        i += 1;
        continue;
      }
      if ((prevV.isEmpty || _vowels.contains(prevV)) &&
          !m.contains(_sukun) &&
          m.isEmpty &&
          !_vowels.contains(prevV)) {
        out.add((longC, false));
        i += 1;
        continue;
      }
    }

    String? cons;
    if (c == 'ة') {
      if (lastInPhrase) {
        i += 1;
        continue;
      }
      cons = 't';
    } else {
      cons = _cons[c];
    }
    if (cons == null) {
      i += 1;
      continue;
    }

    out.add((cons, false));
    if ((c == 'أ' || c == 'إ') &&
        m.intersection({..._shortVowels.keys, ..._tanweenVowels.keys, _sukun}).isEmpty &&
        nxt != null &&
        !'اوي'.contains(nxt.$1)) {
      m = {...m, c == 'إ' ? _kasra : _fatha};
    }
    if (m.contains(_shadda)) out.add((cons, false));
    if (m.contains(_dagger)) out.add(('aː', false));

    final tvHit = m.intersection(_tanweenVowels.keys.toSet());
    final svHit = m.intersection(_shortVowels.keys.toSet());
    if (tvHit.isNotEmpty) {
      final v = _tanweenVowels[tvHit.first]!;
      if (lastInPhrase) {
        if (v == 'a' && c != 'ة') out.add(('aː', false));
      } else {
        out.addAll([(v, true), ('n', true)]);
      }
    } else if (svHit.isNotEmpty) {
      final v = _shortVowels[svHit.first]!;
      if (!(last && lastInPhrase)) {
        out.add((v, last));
      }
    }
    i += 1;
  }
  return (out, wasl);
}

List<String> _emphasis(List<String> seq) {
  final out = List<String>.from(seq);
  for (var k = 0; k < out.length; k++) {
    final p = out[k];
    if (p != 'a' && p != 'aː') continue;
    final prev = k > 0 ? out[k - 1] : '';
    final nxt = k + 1 < out.length ? out[k + 1] : '';
    if (_emphatic.contains(prev) || _backingBefore.contains(prev) || _emphatic.contains(nxt)) {
      out[k] = p == 'a' ? 'ɑ' : 'ɑː';
    }
  }
  return out;
}

int? _syllableStress(List<String> phones) {
  final vidx = [for (var k = 0; k < phones.length; k++) if (_vowels.contains(phones[k])) k];
  if (vidx.isEmpty) return null;
  final syl = <(int, int)>[];
  for (var j = 0; j < vidx.length; j++) {
    final k = vidx[j];
    var coda = j + 1 < vidx.length ? (vidx[j + 1] - k - 2) : (phones.length - k - 1);
    if (coda < 0) coda = 0;
    final isLong = _longVowels.contains(phones[k]);
    final w = (!isLong && coda == 0) ? 1 : (((isLong ? 1 : 0) + coda == 1) ? 2 : 3);
    syl.add((k, w));
  }
  if (syl.length == 1) return syl[0].$1;
  if (syl.last.$2 == 3) return syl.last.$1;
  if (syl[syl.length - 2].$2 >= 2 || syl.length == 2) return syl[syl.length - 2].$1;
  return syl[syl.length - 3].$1;
}

Future<Phonemized> phonemize(
  String text, {
  required Future<List<String>> Function(List<String>) diacritizer,
}) async {
  if (text.trim().isEmpty) {
    throw ArgumentError('text must not be empty');
  }
  final parts = splitPhrases(text);
  if (parts.isEmpty) {
    throw NothingToPronounce('the text has nothing to pronounce');
  }
  final dia = await diacritizer([for (final (p, _) in parts) p]);

  final rawPhones = <_Phone>[_Phone('^', -1)];
  var wi = 0;
  for (var idx = 0; idx < parts.length; idx++) {
    final (_, punct) = parts[idx];
    final dphrase = dia[idx];
    final words = dphrase.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final pw = <(List<(String, bool)>, bool)>[];
    for (var j = 0; j < words.length; j++) {
      pw.add(_wordPhones(words[j], j == 0, j == words.length - 1));
    }

    for (var j = 1; j < pw.length; j++) {
      if (pw[j].$2 && pw[j - 1].$1.isNotEmpty) {
        final prev = pw[j - 1].$1;
        final last = prev.last.$1;
        if (_longVowels.contains(last)) {
          prev[prev.length - 1] = (_longToShort[last]!, false);
        } else if (!_vowels.contains(last)) {
          final prevBare = _stripMarks(words[j - 1]);
          final helper = const {'هم', 'أنتم', 'لكم', 'عليهم', 'بكم', 'منهم'}.contains(prevBare)
              ? 'u'
              : (prevBare == 'من' ? 'a' : 'i');
          prev.add((helper, false));
        } else if (prev.last.$2) {
          prev[prev.length - 1] = (last, false);
        }
      }
    }

    for (var j = 1; j < pw.length; j++) {
      if (_stripMarks(words[j]) == 'الله' && pw[j - 1].$1.isNotEmpty && pw[j - 1].$1.last.$1 == 'i') {
        pw[j] = (
          [for (final (p, o) in pw[j].$1) (p == 'lˤ' ? 'l' : p, o)],
          pw[j].$2,
        );
      }
    }

    for (var j = 0; j < pw.length; j++) {
      final seq = pw[j].$1;
      if (seq.isEmpty) continue;
      final ps = _emphasis([for (final (p, _) in seq) p]);
      final st = _syllableStress(ps);
      if (j > 0) rawPhones.add(_Phone(' ', -1));
      for (var k = 0; k < ps.length; k++) {
        rawPhones.add(_Phone(ps[k], wi, k == st ? 1 : 0));
      }
      wi += 1;
    }
    rawPhones.add(_Phone(punct.isNotEmpty ? punct : ' ', -1));
  }

  if (rawPhones.last.p == ' ') rawPhones.removeLast();
  rawPhones.add(_Phone(r'$', -1));

  final symbols = <String>[];
  final stress = <int>[];
  for (final x in rawPhones) {
    final String s;
    if (x.p == '^') {
      s = _bos;
    } else if (x.p == r'$') {
      s = _eos;
    } else if (x.p == ' ') {
      s = _sp;
    } else if (x.word < 0) {
      s = _punctMap[x.p] ?? ',';
    } else {
      s = x.p;
    }

    if (_punctuation.contains(s) && symbols.isNotEmpty && _punctuation.contains(symbols.last)) {
      continue;
    }
    if (_punctuation.contains(s) && symbols.isNotEmpty && symbols.last == _sp) {
      symbols.removeLast();
      stress.removeLast();
    }
    symbols.add(s);
    stress.add(x.stress);
  }

  if (!symbols.any(_phoneSet.contains)) {
    throw NothingToPronounce('the text has nothing to pronounce');
  }

  return Phonemized(
    symbols: symbols,
    ids: [for (final s in symbols) symbolToId[s] ?? symbolToId[_unk]!],
    stress: stress,
    diacritized: dia,
  );
}
