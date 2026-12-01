import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'arabic_frontend.dart';
import 'catt_diacritizer.dart';
import 'numbers.dart';

const Map<String, String> voiceLabels = {
  'a000': 'مساعدة · Assistant (F)',
  'am6': 'مساعد · Assistant (M)',
  'nf2': 'أخبار · News (F)',
  'nm2': 'أخبار · News (M)',
  'sf1': 'قصص · Story (F)',
  'sm3': 'قصص · Story (M)',
  'pf4': 'إعلان · Promo (F)',
  'pm2': 'إعلان · Promo (M)',
  'ms06': 'صوت ذكوري · Male',
};

class TtsVoice {
  final int index;
  final String code;
  final String label;

  const TtsVoice({
    required this.index,
    required this.code,
    required this.label,
  });
}

class TtsResult {
  final Uint8List wavBytes;
  final String diacritizedText;
  final double audioSeconds;
  final double elapsedSeconds;

  const TtsResult({
    required this.wavBytes,
    required this.diacritizedText,
    required this.audioSeconds,
    required this.elapsedSeconds,
  });

  double get rtfSpeed => elapsedSeconds > 0 ? audioSeconds / elapsedSeconds : 0;
}

class VocaTtsEngine {
  static const int maxChars = 3000;
  static final RegExp _sentenceEnd = RegExp(r'(?<=[.!?؟…])\s+(?=\S)');
  static final RegExp _clauseEnd = RegExp(r'(?<=[،,;؛:])\s+');

  final OnnxRuntime _ort = OnnxRuntime();
  final CattDiacritizer _diacritizer = CattDiacritizer();

  OrtSession? _ttsSession;
  int _sampleRate = 24000;
  int _maxTokens = 512;
  List<TtsVoice> _voices = const [];

  bool get isReady => _ttsSession != null;
  int get sampleRate => _sampleRate;
  List<TtsVoice> get voices => _voices;

  Future<void> init({int threads = 2}) async {
    if (_ttsSession != null) return;

    final metaRaw = await rootBundle.loadString('assets/models/tts/model.json');
    final meta = jsonDecode(metaRaw) as Map<String, dynamic>;
    _sampleRate = (meta['sample_rate'] as num).toInt();
    _maxTokens = (meta['max_tokens'] as num).toInt();

    final rawVoices = List<String>.from(meta['voices'] as List);
    _voices = [
      for (var i = 0; i < rawVoices.length; i++)
        TtsVoice(
          index: i,
          code: rawVoices[i],
          label: voiceLabels[rawVoices[i]] ?? rawVoices[i],
        ),
    ];

    final opts = OrtSessionOptions(
      intraOpNumThreads: threads,
      interOpNumThreads: 1,
    );
    _ttsSession = await _ort.createSessionFromAsset(
      'assets/models/tts/model.onnx',
      options: opts,
    );

    await _diacritizer.init(_ort, threads: threads);
  }

  Future<void> dispose() async {
    await _ttsSession?.close();
    _ttsSession = null;
    await _diacritizer.dispose();
  }

  List<String> _splitPiece(String text) {
    final parts = text.split(_clauseEnd).where((p) => p.trim().isNotEmpty).toList();
    if (parts.length > 1) return parts;
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 2) return [];
    final half = words.length ~/ 2;
    return [words.sublist(0, half).join(' '), words.sublist(half).join(' ')];
  }

  Future<TtsResult> speak({
    required String text,
    required int voiceIndex,
    double speed = 1.0,
    double pitchShift = 0.0,
    double pitchRange = 1.0,
    int? maxChars,
  }) async {
    final session = _ttsSession;
    if (session == null) {
      throw StateError('VocaTtsEngine is not initialized');
    }

    var input = text.trim();
    if (maxChars != null && input.length > maxChars) {
      input = input.substring(0, maxChars);
    }
    if (input.isEmpty) {
      throw ArgumentError('اكتب نصًا أولًا. Type some text first.');
    }
    if (!'.!?؟…'.contains(input[input.length - 1])) {
      input = '$input.';
    }

    final sw = Stopwatch()..start();
    final maxAllowedTokens = _maxTokens - 12;
    final gapLen = (0.12 * _sampleRate).toInt();
    final waves = <List<double>>[];
    final diacritizedLines = <String>[];

    Future<void> readPiece(String piece) async {
      final Phonemized phones;
      try {
        phones = await phonemize(piece, diacritizer: _diacritizer.diacritizeBatch);
      } on NothingToPronounce {
        return;
      }

      if (phones.length <= maxAllowedTokens) {
        final tokensVal = await OrtValue.fromList(
          Int64List.fromList(phones.ids),
          [1, phones.length],
        );
        final stressVal = await OrtValue.fromList(
          Int64List.fromList(phones.stress),
          [1, phones.length],
        );
        final voiceVal = await OrtValue.fromList(
          Int64List.fromList([voiceIndex]),
          [1],
        );
        final speedVal = await OrtValue.fromList(
          Float32List.fromList([speed]),
          [1],
        );
        final pitchShiftVal = await OrtValue.fromList(
          Float32List.fromList([pitchShift * 0.058]),
          [1],
        );
        final pitchRangeVal = await OrtValue.fromList(
          Float32List.fromList([pitchRange]),
          [1],
        );

        Map<String, OrtValue>? outputs;
        try {
          outputs = await session.run({
            'tokens': tokensVal,
            'stress': stressVal,
            'voice': voiceVal,
            'speed': speedVal,
            'pitch_shift': pitchShiftVal,
            'pitch_range': pitchRangeVal,
          });
          final audioVal = outputs['audio'] ?? outputs.values.first;
          final rawAudio = await audioVal.asFlattenedList();
          waves.add([for (final v in rawAudio) (v as num).toDouble()]);
          diacritizedLines.add(phones.diacritized.join(' '));
        } finally {
          await tokensVal.dispose();
          await stressVal.dispose();
          await voiceVal.dispose();
          await speedVal.dispose();
          await pitchShiftVal.dispose();
          await pitchRangeVal.dispose();
          if (outputs != null) {
            for (final v in outputs.values) {
              await v.dispose();
            }
          }
        }
        return;
      }

      for (final part in _splitPiece(piece)) {
        await readPiece(part);
      }
    }

    final expanded = expandNumbers(input);
    for (final sentence in expanded.split(_sentenceEnd)) {
      if (sentence.trim().isNotEmpty) {
        await readPiece(sentence);
      }
    }

    if (waves.isEmpty) {
      throw NothingToPronounce('لا يوجد نص عربي للقراءة. There is no Arabic text to read.');
    }

    var totalSamples = 0;
    for (var i = 0; i < waves.length; i++) {
      totalSamples += waves[i].length;
      if (i < waves.length - 1) totalSamples += gapLen;
    }

    final combined = Float64List(totalSamples);
    var offset = 0;
    var peak = 0.0;
    for (var i = 0; i < waves.length; i++) {
      for (final sample in waves[i]) {
        combined[offset++] = sample;
        final absVal = sample.abs();
        if (absVal > peak) peak = absVal;
      }
      if (i < waves.length - 1) {
        offset += gapLen;
      }
    }

    final scale = peak > 0 ? (0.9 / peak) : 1.0;
    final pcm16 = Int16List(totalSamples);
    for (var i = 0; i < totalSamples; i++) {
      final s = (combined[i] * scale * 32767.0).round();
      pcm16[i] = math.max(-32768, math.min(32767, s));
    }

    sw.stop();
    final audioSeconds = totalSamples / _sampleRate;
    final elapsedSeconds = sw.elapsedMicroseconds / 1e6;

    return TtsResult(
      wavBytes: _encodeWav(pcm16, _sampleRate),
      diacritizedText: diacritizedLines.join('\n'),
      audioSeconds: audioSeconds,
      elapsedSeconds: elapsedSeconds,
    );
  }

  Uint8List _encodeWav(Int16List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final buffer = ByteData(44 + dataSize);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM chunk size
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    buffer.setUint16(32, 2, Endian.little); // Block align
    buffer.setUint16(34, 16, Endian.little); // Bits per sample
    writeAscii(36, 'data');
    buffer.setUint32(40, dataSize, Endian.little);

    final bytes = buffer.buffer.asUint8List();
    bytes.setRange(44, 44 + dataSize, samples.buffer.asUint8List());
    return bytes;
  }
}
