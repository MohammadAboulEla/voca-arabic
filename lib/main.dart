import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'models/app_settings.dart';
import 'pages/settings_page.dart';
import 'tts/audio_exporter.dart';
import 'tts/voca_tts_engine.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Check if the platform is Windows
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();

    WindowOptions windowOptions = const WindowOptions(
      size: Size(600, 800),
      center: true,
      title: 'Voca Arabic',
    );

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(const VocaArabicApp());
}

class VocaArabicApp extends StatefulWidget {
  const VocaArabicApp({super.key});

  @override
  State<VocaArabicApp> createState() => _VocaArabicAppState();
}

class _VocaArabicAppState extends State<VocaArabicApp> {
  AppSettings _settings = const AppSettings();

  ThemeData _buildTheme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F6CBD),
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Voca Arabic · Offline TTS',
      debugShowCheckedModeBanner: false,
      themeMode: _settings.themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: VocaHomePage(
        settings: _settings,
        onSettingsChanged: (next) => setState(() => _settings = next),
      ),
    );
  }
}

class VocaHomePage extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  const VocaHomePage({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<VocaHomePage> createState() => _VocaHomePageState();
}

class _VocaHomePageState extends State<VocaHomePage> {
  final VocaTtsEngine _engine = VocaTtsEngine();
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController _textController = TextEditingController(
    text: AppSettings.examples.first.text,
  );

  bool _initializing = true;
  bool _synthesizing = false;
  bool _exporting = false;
  bool _isPlaying = false;
  bool _textExpanded = false;
  String? _initError;
  String? _statusInfo;
  String? _diacritizedText;
  String? _lastWavPath;
  Uint8List? _lastWavBytes;

  int _selectedVoiceIndex = 0;
  double _speed = 1.0;
  double _pitchShift = 0.0;
  double _pitchRange = 1.0;

  @override
  void initState() {
    super.initState();
    _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlaying = state == PlayerState.playing);
    });
    _initEngine();
  }

  Future<void> _initEngine() async {
    try {
      await _engine.init(threads: 2);
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _initError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _initError = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _player.dispose();
    _textController.dispose();
    _engine.dispose();
    super.dispose();
  }

  Future<void> _speak() async {
    if (_synthesizing || !_engine.isReady) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _synthesizing = true;
      _statusInfo = null;
    });

    try {
      await _player.stop();
      final result = await _engine.speak(
        text: _textController.text,
        voiceIndex: _selectedVoiceIndex,
        speed: _speed,
        pitchShift: _pitchShift,
        pitchRange: _pitchRange,
        maxChars: widget.settings.maxChars,
      );

      final dir = await getTemporaryDirectory();
      final wavFile = File('${dir.path}${Platform.pathSeparator}voca_output.wav');
      await wavFile.writeAsBytes(result.wavBytes, flush: true);

      if (!mounted) return;
      setState(() {
        _lastWavPath = wavFile.path;
        _lastWavBytes = result.wavBytes;
        _diacritizedText = result.diacritizedText;
        _statusInfo =
            '${result.audioSeconds.toStringAsFixed(1)} s · '
            '${result.elapsedSeconds.toStringAsFixed(2)} s '
            '(${result.rtfSpeed.toStringAsFixed(1)}× real time)';
      });

      await _player.play(DeviceFileSource(wavFile.path));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _synthesizing = false);
    }
  }

  Future<void> _togglePlay() async {
    final path = _lastWavPath;
    if (path == null) return;
    if (_isPlaying) {
      await _player.stop();
    } else {
      await _player.play(DeviceFileSource(path));
    }
  }

  Future<void> _exportAudio(AudioExportFormat format) async {
    final wavPath = _lastWavPath;
    final wavBytes = _lastWavBytes;
    if (_exporting || wavPath == null || wavBytes == null) return;

    setState(() => _exporting = true);
    try {
      final savedUri = await AudioExporter.saveWithDialog(
        wavPath: wavPath,
        wavBytes: wavBytes,
        format: format,
        saveOggAsMp3: widget.settings.saveOggAsMp3,
      );
      if (!mounted || savedUri == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تم حفظ الملف بصيغة ${format.label}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _applyExample(ExamplePreset preset) {
    _textController.text = preset.text;
    final match = _engine.voices.where((v) => v.code == preset.voiceCode).firstOrNull;
    setState(() {
      if (match != null) _selectedVoiceIndex = match.index;
    });
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          settings: widget.settings,
          onSettingsChanged: widget.onSettingsChanged,
          onSelectExample: (preset) {
            _applyExample(preset);
            _speak();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final defaultFormat = widget.settings.defaultExportFormat;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.graphic_eq, size: 22),
            SizedBox(width: 8),
            Text('Voca Arabic'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Light theme' : 'Dark theme',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () {
              widget.onSettingsChanged(
                widget.settings.copyWith(
                  themeMode: isDark ? ThemeMode.light : ThemeMode.dark,
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'الإعدادات · Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _initializing
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Loading models ...',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )
          : _initError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Failed to load models:\n$_initError',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'النص العربي · Arabic Text',
                                  style: theme.textTheme.labelLarge,
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: _textExpanded ? 'تصغير الحقل' : 'توسيع الحقل',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    _textExpanded ? Icons.unfold_less : Icons.unfold_more,
                                    size: 20,
                                  ),
                                  onPressed: () =>
                                      setState(() => _textExpanded = !_textExpanded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: TextField(
                                controller: _textController,
                                minLines: _textExpanded ? 8 : 3,
                                maxLines: null,
                                maxLength: widget.settings.maxChars,
                                style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                                decoration: const InputDecoration(
                                  hintText: 'اكتب النص العربي هنا...',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                return DropdownMenu<int>(
                                  width: constraints.maxWidth,
                                  initialSelection: _selectedVoiceIndex,
                                  label: const Text('الصوت · Voice'),
                                  leadingIcon: const Icon(
                                    Icons.record_voice_over_outlined,
                                  ),
                                  inputDecorationTheme: InputDecorationTheme(
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: BorderSide(color: Colors.grey.shade400),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: const BorderSide(
                                        color: Colors.blue,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  menuStyle: MenuStyle(
                                    shape: WidgetStatePropertyAll(
                                      RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                  dropdownMenuEntries: [
                                    for (final v in _engine.voices)
                                      DropdownMenuEntry<int>(
                                        value: v.index,
                                        label: v.label,
                                      ),
                                  ],
                                  onSelected: (v) {
                                    if (v != null)
                                      setState(() => _selectedVoiceIndex = v);
                                  },
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: ExpansionTile(
                                title: const Text('خصائص الصوت · Voice Settings'),
                                tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                                childrenPadding: const EdgeInsets.only(top: 4),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                collapsedShape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                children: [
                                  _SliderRow(
                                    label: 'Speed',
                                    valueLabel: '${_speed.toStringAsFixed(2)}×',
                                    value: _speed,
                                    min: 0.6,
                                    max: 1.6,
                                    divisions: 20,
                                    onChanged: (v) => setState(() => _speed = v),
                                  ),
                                  _SliderRow(
                                    label: 'Pitch shift',
                                    valueLabel: '${_pitchShift.toStringAsFixed(1)} st',
                                    value: _pitchShift,
                                    min: -4.0,
                                    max: 4.0,
                                    divisions: 16,
                                    onChanged: (v) => setState(() => _pitchShift = v),
                                  ),
                                  _SliderRow(
                                    label: 'Pitch range',
                                    valueLabel: _pitchRange.toStringAsFixed(1),
                                    value: _pitchRange,
                                    min: 0.0,
                                    max: 2.0,
                                    divisions: 20,
                                    onChanged: (v) => setState(() => _pitchRange = v),
                                  ),
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: TextButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _speed = 1.0;
                                          _pitchShift = 0.0;
                                          _pitchRange = 1.0;
                                        });
                                      },
                                      icon: const Icon(Icons.restart_alt, size: 18),
                                      label: const Text('Reset'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _synthesizing ? null : _speak,
                        icon: _synthesizing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.play_arrow_rounded),
                        label: Text(_synthesizing ? 'جاري التوليد...' : 'تحدّث · Speak'),
                      ),
                    ),
                    if (_lastWavPath != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _togglePlay,
                              icon: Icon(
                                _isPlaying ? Icons.stop_rounded : Icons.replay_rounded,
                              ),
                              label: Text(_isPlaying ? 'إيقاف' : 'إعادة'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: _exporting
                                  ? null
                                  : () => _exportAudio(defaultFormat),
                              icon: _exporting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.download_rounded),
                              label: Text('حفظ ${defaultFormat.label}'),
                            ),
                          ),
                          const SizedBox(width: 4),
                          PopupMenuButton<AudioExportFormat>(
                            enabled: !_exporting,
                            tooltip: 'اختر صيغة أخرى',
                            icon: const Icon(Icons.arrow_drop_down_circle_outlined),
                            onSelected: _exportAudio,
                            itemBuilder: (context) => [
                              for (final fmt in AudioExportFormat.values)
                                PopupMenuItem(
                                  value: fmt,
                                  child: Text('${fmt.label} (.${fmt.ext})'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    if (_statusInfo != null ||
                        (widget.settings.showDiacritizedText &&
                            _diacritizedText != null)) ...[
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_statusInfo != null)
                                Row(
                                  children: [
                                    Icon(
                                      Icons.speed,
                                      size: 18,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _statusInfo!,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: theme.colorScheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              if (widget.settings.showDiacritizedText &&
                                  _diacritizedText != null) ...[
                                if (_statusInfo != null) const Divider(height: 20),
                                Row(
                                  children: [
                                    Text(
                                      'النص المشكّل · Diacritized',
                                      style: theme.textTheme.labelLarge,
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'نسخ',
                                      icon: const Icon(Icons.copy_rounded, size: 18),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: _diacritizedText!),
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ النص المشكّل'),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: SelectableText(
                                    _diacritizedText!,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      height: 1.7,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 88, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: 58, child: Text(valueLabel, textAlign: TextAlign.end)),
      ],
    );
  }
}
