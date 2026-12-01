import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../tts/audio_exporter.dart';

class SettingsPage extends StatelessWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;
  final ValueChanged<ExamplePreset> onSelectExample;

  const SettingsPage({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    required this.onSelectExample,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات · Settings'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionHeader(title: 'المظهر · Appearance', theme: theme),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('السمة (Theme)', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto),
                              label: Text('System'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode),
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (selected) {
                            onSettingsChanged(
                              settings.copyWith(themeMode: selected.first),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _SectionHeader(title: 'العرض والتصدير · Display & Export', theme: theme),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.text_fields),
                      title: const Text('إظهار النص المشكّل'),
                      subtitle: const Text('Show diacritized text after synthesis'),
                      value: settings.showDiacritizedText,
                      onChanged: (value) {
                        onSettingsChanged(
                          settings.copyWith(showDiacritizedText: value),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: DropdownButtonFormField<AudioExportFormat>(
                        initialValue: settings.defaultExportFormat,
                        decoration: const InputDecoration(
                          labelText: 'صيغة الحفظ الافتراضية · Default Export Format',
                          prefixIcon: Icon(Icons.audio_file_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final fmt in AudioExportFormat.values)
                            DropdownMenuItem(
                              value: fmt,
                              child: Text('${fmt.label} (.${fmt.ext})'),
                            ),
                        ],
                        onChanged: (fmt) {
                          if (fmt != null) {
                            onSettingsChanged(
                              settings.copyWith(defaultExportFormat: fmt),
                            );
                          }
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.drive_file_rename_outline),
                      title: const Text('حفظ OGG بامتداد .mp3'),
                      subtitle: const Text('Save .ogg audio file as .mp3'),
                      value: settings.saveOggAsMp3,
                      onChanged: (value) {
                        onSettingsChanged(
                          settings.copyWith(saveOggAsMp3: value),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: DropdownButtonFormField<int?>(
                        initialValue: settings.maxChars,
                        decoration: const InputDecoration(
                          labelText: 'الحد الأقصى لطول النص · Max Text Length',
                          prefixIcon: Icon(Icons.notes_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('بدون حد · Unlimited'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 3000,
                            child: Text('3,000 حرف (حد العرض التجريبي)'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 10000,
                            child: Text('10,000 حرف'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 50000,
                            child: Text('50,000 حرف'),
                          ),
                        ],
                        onChanged: (val) {
                          onSettingsChanged(settings.copyWith(maxChars: val));
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionHeader(title: 'أمثلة للاختبار · Test Examples', theme: theme),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < AppSettings.examples.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        leading: CircleAvatar(
                          child: Text('${i + 1}'),
                        ),
                        title: Text(AppSettings.examples[i].title),
                        subtitle: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            AppSettings.examples[i].text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: const Icon(Icons.play_circle_outline),
                        onTap: () {
                          onSelectExample(AppSettings.examples[i]);
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final ThemeData theme;

  const _SectionHeader({required this.title, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
