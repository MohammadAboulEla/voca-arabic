# Voca Arabic · Offline Arabic TTS

An offline Modern Standard Arabic (MSA / الفصحى) Text-to-Speech Flutter app for **Windows** and **Android**, running completely on-device with ONNX Runtime.

## Demo

https://github.com/user-attachments/assets/2d18ec54-23a6-4fe6-b9c0-8cd487b9a4ea

## Features

- **100% Offline Inference**: Bundles `tiny-voca-arabic-v2.1` (24 kHz mono, 4.5M params) and the `CATT` encoder-decoder diacritizer (`ed_model` v2) using `flutter_onnxruntime`.
- **8 Synthetic MSA Voices** across 4 styles (Assistant, News, Story, Promo — male & female).
- **Full Arabic Text Pipeline in Dart**:
  - Western & Arabic-Indic number expansion (`lib/tts/numbers.dart`)
  - Automatic diacritization via CATT ONNX (`lib/tts/catt_tokenizer.dart`, `lib/tts/catt_diacritizer.dart`)
  - Rule-based MSA G2P, *hamzat al-wasl* liaison, emphasis backing, and syllable-weight stress (`lib/tts/arabic_frontend.dart`)
  - Automatic sentence/clause chunking for long texts (`lib/tts/voca_tts_engine.dart`)
- **Voice Controls**: Speed (`0.6×`–`1.6×`), Pitch shift (`-4` to `+4` semitones), and Pitch range (`0.0`–`2.0`).
- **Multi-Format Audio Export**: Save synthesized speech as **MP3** (default), **WAV**, **M4A (AAC)**, **OGG (Opus)**, or **FLAC** (`lib/tts/audio_exporter.dart`), with an option to save `.ogg` files with a `.mp3` extension.
- **Settings & Themes**: Light / Dark / System theme, show/hide diacritized text, configurable max text length (default: unlimited), and built-in test examples (`lib/pages/settings_page.dart`).

## Project Structure

```text
lib/
  main.dart                  # App entry point, Material 3 UI, Light/Dark themes
  models/app_settings.dart   # Settings state & example presets
  pages/settings_page.dart   # Settings screen (theme, export, max length, examples)
  tts/
    numbers.dart             # Number-to-MSA-word expander
    catt_tokenizer.dart      # Buckwalter & tashkeel tokenizer
    catt_diacritizer.dart    # CATT encoder-decoder ONNX runner
    arabic_frontend.dart     # MSA G2P, stress, and symbol ID mapping
    voca_tts_engine.dart     # Chunking, ONNX TTS inference, WAV encoding
    audio_exporter.dart      # FFmpeg multi-format encoder & save dialog
assets/
  models/
    catt/                    # encoder.onnx, decoder.onnx
    tts/                     # model.onnx, model.json
```

## Build & Run

### Prerequisites
- Flutter SDK (`3.47+`)
- Windows: Visual Studio C++ build tools
- Android: Android SDK & NDK

### Analyze & Test
```powershell
flutter analyze
flutter test
```

### Windows
```powershell
flutter run -d windows
flutter build windows --release
```
Output executable: `build\windows\x64\runner\Release\voca_arabic.exe`

### Android
For a smaller APK (~190 MB vs ~382 MB universal), target `android-arm64` or split by ABI:
```powershell
flutter run --release --target-platform android-arm64
flutter build apk --release --split-per-abi
```

## Credits

- **TTS Model**: [oddadmix/tiny-voca-arabic-v2.1](https://huggingface.co/oddadmix/tiny-voca-arabic-v2.1) (Apache-2.0), based on [n4ze3m/tiny-voca](https://huggingface.co/n4ze3m/tiny-voca).
- **Arabic Diacritizer**: [CATT](https://github.com/abjadai/catt) by Abjad AI (Apache-2.0).
