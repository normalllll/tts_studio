import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';

Future<void> saveReference(
  BuildContext context,
  WidgetRef ref,
  HistoryEntry entry,
) async {
  final name = TextEditingController(
    text: entry.text.trim().characters.take(16).toString(),
  );
  final original = jsonObject(jsonDecode(entry.paramsJson));
  final metadata = jsonObject(jsonDecode(entry.metadataJson));
  final role = TextEditingController(text: roleOf(original));
  var random = false;
  final words = TextEditingController(text: entry.text);
  final start = TextEditingController(text: '0');
  final end = TextEditingController(
    text: entry.durationSecs.toStringAsFixed(3),
  );
  Directory? temp;
  var preset = entry.engineId == 'qwen3tts';
  Future<String> clip() async {
    final a = double.parse(start.text), b = double.parse(end.text);
    if (!(a >= 0 && a < b && b <= entry.durationSecs + .001)) {
      throw FormatException(t.production.badRange);
    }
    if (a == 0 && (b - entry.durationSecs).abs() <= .001) {
      return entry.audioPath;
    }
    temp ??= await Directory.systemTemp.createTemp('studio-ref-');
    final path = p.join(
      temp!.path,
      '${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    await wave(path, await pcm(entry.audioPath, start: a, duration: b - a));
    return path;
  }

  try {
    await showFrostFormDialog(
      context: context,
      title: t.production.reference,
      submitLabel: t.common.save,
      sections: [
        FrostFormSection(
          children: [
            FrostTextField(controller: name, label: t.library.name),
            if (entry.engineId == 'qwen3tts')
              FrostTextField(controller: role, label: t.production.actor),
            FrostText(t.production.literal, role: FrostTextRole.footnote),
            FrostTextField(
              controller: words,
              label: t.library.referenceText,
              minLines: 2,
              maxLines: 5,
            ),
            Row(
              children: [
                Expanded(
                  child: FrostTextField(
                    controller: start,
                    label: t.production.start,
                  ),
                ),
                const SizedBox(width: FrostGap.group),
                Expanded(
                  child: FrostTextField(
                    controller: end,
                    label: t.production.end,
                  ),
                ),
              ],
            ),
            FrostButton.plain(
              label: t.params.preview,
              onPressed: () async {
                try {
                  final path = await clip();
                  if (context.mounted) {
                    await ref.read(playbackProvider.notifier).play(path);
                  }
                } catch (e) {
                  FrostToast.error(errorText(e));
                }
              },
            ),
            if (entry.engineId == 'qwen3tts')
              StatefulBuilder(
                builder: (context, update) => FrostWrap(
                  children: [
                    FrostTag(
                      label: t.production.saveStyle,
                      selected: preset,
                      onPressed: () => update(() => preset = !preset),
                    ),
                    if (preset && metadata['seed'] != null)
                      FrostTag(
                        label: t.production.randomSeed,
                        selected: random,
                        onPressed: () => update(() => random = !random),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
      onSubmit: () async {
        try {
          final label = name.text.trim();
          if (label.isEmpty || (preset && words.text.trim().isEmpty)) {
            throw FormatException(t.params.required);
          }
          final id = entry.engineId;
          if (preset &&
              ref
                  .read(settingsProvider)
                  .presets(id)
                  .any((s) => s.name == label)) {
            throw FormatException(t.production.duplicate);
          }
          final path = await clip();
          final asset = await ref
              .read(assetLibraryContentProvider.notifier)
              .importAsset(
                AssetImport(
                  kind: 'reference',
                  source: path,
                  name: label,
                  text: words.text.trim(),
                  language: '',
                  model: '',
                ),
              );
          if (preset) {
            final params = {
              ...original,
              if (role.text.trim().isNotEmpty) '_role': role.text.trim(),
              '_preview': asset.previewPath,
              'seed': random ? null : metadata['seed'] ?? original['seed'],
              if (metadata['lora_scale'] != null)
                'lora_scale': metadata['lora_scale'],
            };
            params['reference'] = asset.directory;
            params['ref_text'] = words.text.trim();
            if ((params['voice'] ?? '') != '') {
              params['semantic_reference'] = true;
            }
            final settings = ref.read(settingsProvider);
            await ref
                .read(settingsProvider.notifier)
                .save(
                  settings.withPresets(id, [
                    ...settings.presets(id),
                    Preset(name: label, params: params),
                  ]),
                );
          }
          FrostToast.success(t.library.imported(name: label));
          return true;
        } catch (e) {
          FrostToast.error(errorText(e));
          return false;
        }
      },
    );
  } finally {
    for (final c in [name, role, words, start, end]) {
      WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    }
    if (temp != null) {
      if (context.mounted &&
          p.isWithin(temp!.path, ref.read(playbackProvider).path ?? '')) {
        await ref.read(playbackProvider.notifier).stop();
      }
      try {
        await temp!.delete(recursive: true);
      } on FileSystemException {
        /* A preview may still be open. */
      }
    }
  }
}
