import 'dart:typed_data';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'catt_tokenizer.dart';

/// Offline ONNX implementation of `CATTEncoderDecoder` (`catt_tashkeel/models.py`).
class CattDiacritizer {
  final TashkeelTokenizer _tokenizer = TashkeelTokenizer();
  OrtSession? _encoder;
  OrtSession? _decoder;

  Future<void> init(OnnxRuntime ort, {int threads = 2}) async {
    if (_encoder != null && _decoder != null) return;
    final opts = OrtSessionOptions(
      intraOpNumThreads: threads,
      interOpNumThreads: 1,
    );
    _encoder = await ort.createSessionFromAsset(
      'assets/models/catt/encoder.onnx',
      options: opts,
    );
    _decoder = await ort.createSessionFromAsset(
      'assets/models/catt/decoder.onnx',
      options: opts,
    );
  }

  Future<void> dispose() async {
    await _encoder?.close();
    await _decoder?.close();
    _encoder = null;
    _decoder = null;
  }

  List<bool> _makePadMask(List<int> q, List<int> k, int qPad, int kPad) {
    final lq = q.length;
    final lk = k.length;
    final out = List<bool>.filled(lq * lk, false);
    for (var i = 0; i < lq; i++) {
      final qOk = q[i] != qPad;
      for (var j = 0; j < lk; j++) {
        out[i * lk + j] = qOk && (k[j] != kPad);
      }
    }
    return out;
  }

  List<bool> _makeTrgMask(List<int> trg, int trgPad) {
    final l = trg.length;
    final out = List<bool>.filled(l * l, false);
    for (var i = 0; i < l; i++) {
      final qOk = trg[i] != trgPad;
      for (var j = 0; j <= i; j++) {
        out[i * l + j] = qOk && (trg[j] != trgPad);
      }
    }
    return out;
  }

  Future<String> diacritizePhrase(String text) async {
    final encoder = _encoder;
    final decoder = _decoder;
    if (encoder == null || decoder == null) {
      throw StateError('CattDiacritizer not initialized');
    }

    final cleaned = removeNonArabic(text);
    if (cleaned.isEmpty) return '';

    final srcIds = _tokenizer.encode(cleaned);
    final srcLen = srcIds.length;
    final srcPadIdx = _tokenizer.lettersMap['<PAD>']!;
    final trgPadIdx = _tokenizer.tashkeelMap['<PAD>']!;
    final bosIdx = _tokenizer.tashkeelMap['<BOS>']!;
    final spaceIdx = _tokenizer.lettersMap[' ']!;
    final noTashkeelIdx = _tokenizer.tashkeelMap[TashkeelTokenizer.noTashkeelTag]!;

    final srcTensor = await OrtValue.fromList(
      Int64List.fromList(srcIds),
      [1, srcLen],
    );
    final srcMaskTensor = await OrtValue.fromList(
      _makePadMask(srcIds, srcIds, srcPadIdx, srcPadIdx),
      [1, 1, srcLen, srcLen],
    );

    Map<String, OrtValue>? encOutputs;
    try {
      encOutputs = await encoder.run({
        'src': srcTensor,
        'src_mask': srcMaskTensor,
      });
    } finally {
      await srcTensor.dispose();
      await srcMaskTensor.dispose();
    }

    final encSrc = encOutputs.values.first;
    final targetIds = <int>[bosIdx];
    final vocabSize = TashkeelTokenizer.tashkeelList.length;

    try {
      for (var step = 0; step < srcLen - 1; step++) {
        final trgLen = targetIds.length;
        final trgTensor = await OrtValue.fromList(
          Int64List.fromList(targetIds),
          [1, trgLen],
        );
        final trgMaskTensor = await OrtValue.fromList(
          _makeTrgMask(targetIds, trgPadIdx),
          [1, 1, trgLen, trgLen],
        );
        final srcTrgMaskTensor = await OrtValue.fromList(
          _makePadMask(targetIds, srcIds, trgPadIdx, srcPadIdx),
          [1, 1, trgLen, srcLen],
        );

        Map<String, OrtValue>? decOutputs;
        try {
          decOutputs = await decoder.run({
            'trg': trgTensor,
            'enc_src': encSrc,
            'trg_mask': trgMaskTensor,
            'src_trg_mask': srcTrgMaskTensor,
          });
          final predsVal = decOutputs.values.first;
          final flat = await predsVal.asFlattenedList();
          final offset = (trgLen - 1) * vocabSize;
          var bestIdx = 0;
          var bestScore = (flat[offset] as num).toDouble();
          for (var c = 1; c < vocabSize; c++) {
            final score = (flat[offset + c] as num).toDouble();
            if (score > bestScore) {
              bestScore = score;
              bestIdx = c;
            }
          }
          targetIds.add(bestIdx);
          // Apply space mask matching CATTEncoderDecoder._apply_space_mask
          final pos = targetIds.length - 1;
          if (pos < srcLen && srcIds[pos] == spaceIdx) {
            targetIds[pos] = noTashkeelIdx;
          }
        } finally {
          await trgTensor.dispose();
          await trgMaskTensor.dispose();
          await srcTrgMaskTensor.dispose();
          if (decOutputs != null) {
            for (final v in decOutputs.values) {
              await v.dispose();
            }
          }
        }
      }
    } finally {
      await encSrc.dispose();
    }

    return _tokenizer.decode(srcIds, targetIds, userInput: text);
  }

  Future<List<String>> diacritizeBatch(List<String> phrases) async {
    final results = <String>[];
    for (final p in phrases) {
      if (p.trim().isEmpty) {
        results.add('');
      } else {
        results.add(await diacritizePhrase(p));
      }
    }
    return results;
  }
}
