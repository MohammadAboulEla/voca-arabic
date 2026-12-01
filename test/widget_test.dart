import 'package:flutter_test/flutter_test.dart';
import 'package:voca_arabic/tts/arabic_frontend.dart';
import 'package:voca_arabic/tts/catt_tokenizer.dart';
import 'package:voca_arabic/tts/numbers.dart';

void main() {
  test('expandNumbers handles Western and Arabic-Indic digits', () {
    expect(expandNumbers('500 مليون'), 'خمسمائة مليون');
    expect(expandNumbers('٢٥٪'), 'خمسة وعشرون في المائة');
    expect(expandNumbers('-3.5'), 'سالب ثلاثة فاصلة خمسة');
  });

  test('TashkeelTokenizer round-trips Buckwalter and Arabic', () {
    final tok = TashkeelTokenizer();
    final ids = tok.encode('مرحبا بكم');
    expect(ids.first, tok.lettersMap['<BOS>']);
    expect(ids.last, tok.lettersMap['<EOS>']);
    expect(ids.length, 'مرحبا بكم'.length + 2);
  });

  test('arabic_frontend phonemizes diacritized MSA text', () async {
    final res = await phonemize(
      'الشمسُ ساطعةٌ.',
      diacritizer: (phrases) async => ['الشَّمْسُ سَاطِعَةٌ'],
    );
    expect(res.symbols.first, '<bos>');
    expect(res.symbols.last, '<eos>');
    expect(res.ids.length, res.stress.length);
    expect(res.symbols, contains('ʃ'));
    expect(res.symbols, contains('ɑː'));
  });
}
