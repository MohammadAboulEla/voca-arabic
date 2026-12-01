import 'dart:io';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

enum AudioExportFormat {
  wav('WAV', 'wav', 'audio/wav'),
  mp3('MP3', 'mp3', 'audio/mpeg'),
  m4a('M4A (AAC)', 'm4a', 'audio/mp4'),
  ogg('OGG (Opus)', 'ogg', 'audio/ogg'),
  flac('FLAC', 'flac', 'audio/flac');

  final String label;
  final String ext;
  final String mimeType;

  const AudioExportFormat(this.label, this.ext, this.mimeType);
}

class AudioExporter {
  static Future<Uint8List> encode({
    required String wavPath,
    required Uint8List wavBytes,
    required AudioExportFormat format,
  }) async {
    if (format == AudioExportFormat.wav) {
      return wavBytes;
    }

    final dir = await getTemporaryDirectory();
    final outPath = '${dir.path}${Platform.pathSeparator}voca_export.${format.ext}';
    final outFile = File(outPath);
    if (await outFile.exists()) {
      await outFile.delete();
    }

    final args = switch (format) {
      AudioExportFormat.wav => <String>[],
      AudioExportFormat.mp3 => ['-y', '-i', wavPath, '-codec:a', 'libmp3lame', '-qscale:a', '2', outPath],
      AudioExportFormat.m4a => ['-y', '-i', wavPath, '-codec:a', 'aac', '-b:a', '192k', outPath],
      AudioExportFormat.ogg => ['-y', '-i', wavPath, '-codec:a', 'libopus', '-b:a', '128k', outPath],
      AudioExportFormat.flac => ['-y', '-i', wavPath, '-codec:a', 'flac', outPath],
    };

    final session = await FFmpegKit.executeWithArguments(args);
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      final logs = await session.getAllLogsAsString();
      throw Exception('FFmpeg export (${format.label}) failed: ${logs ?? rc}');
    }

    final encoded = await outFile.readAsBytes();
    if (await outFile.exists()) {
      await outFile.delete();
    }
    return encoded;
  }

  static Future<Uri?> saveWithDialog({
    required String wavPath,
    required Uint8List wavBytes,
    required AudioExportFormat format,
    bool saveOggAsMp3 = false,
  }) async {
    final bytes = await encode(
      wavPath: wavPath,
      wavBytes: wavBytes,
      format: format,
    );

    final useMp3Ext = format == AudioExportFormat.ogg && saveOggAsMp3;
    final outExt = useMp3Ext ? 'mp3' : format.ext;
    final mimeType = useMp3Ext ? AudioExportFormat.mp3.mimeType : format.mimeType;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return FilePicker.saveFile(
      dialogTitle: 'حفظ المقطع الصوتي (${format.label})',
      fileName: 'voca_arabic_$stamp.$outExt',
      bytes: bytes,
      mimeType: mimeType,
    );
  }
}
