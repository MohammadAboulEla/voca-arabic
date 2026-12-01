import 'package:flutter/material.dart';
import '../tts/audio_exporter.dart';

class ExamplePreset {
  final String title;
  final String text;
  final String voiceCode;

  const ExamplePreset({
    required this.title,
    required this.text,
    required this.voiceCode,
  });
}

class AppSettings {
  final ThemeMode themeMode;
  final bool showDiacritizedText;
  final AudioExportFormat defaultExportFormat;
  final bool saveOggAsMp3;
  final int? maxChars;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.showDiacritizedText = true,
    this.defaultExportFormat = AudioExportFormat.mp3,
    this.saveOggAsMp3 = false,
    this.maxChars,
  });

  static const List<ExamplePreset> examples = [
    ExamplePreset(
      title: 'مساعدة · Assistant (F)',
      text: 'مرحبًا بكم، هذا نموذج صغير لتحويل النص إلى كلام باللغة العربية الفصحى.',
      voiceCode: 'a000',
    ),
    ExamplePreset(
      title: 'أخبار · News (F)',
      text: 'أعلنت وزارة الصحة اليوم عن افتتاح ثلاثة مستشفيات جديدة بتكلفة تتجاوز 500 مليون.',
      voiceCode: 'nf2',
    ),
    ExamplePreset(
      title: 'قصص · Story (F)',
      text: 'كان يا ما كان، في قديم الزمان، فتاة صغيرة تعيش في بيت على أطراف الغابة.',
      voiceCode: 'sf1',
    ),
    ExamplePreset(
      title: 'إعلان · Promo (M)',
      text: 'اكتشف عالمًا جديدًا من الراحة مع تطبيقنا الجديد، حمّله الآن مجانًا!',
      voiceCode: 'pm2',
    ),
  ];

  static const _unset = Object();

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? showDiacritizedText,
    AudioExportFormat? defaultExportFormat,
    bool? saveOggAsMp3,
    Object? maxChars = _unset,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      showDiacritizedText: showDiacritizedText ?? this.showDiacritizedText,
      defaultExportFormat: defaultExportFormat ?? this.defaultExportFormat,
      saveOggAsMp3: saveOggAsMp3 ?? this.saveOggAsMp3,
      maxChars: identical(maxChars, _unset) ? this.maxChars : maxChars as int?,
    );
  }
}
