import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/library/range.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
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
  final range = RangeDraft(entry.durationSecs);
  final dialog = FrostFormDialogController();
  var preset = entry.engineId == 'qwen3tts';
  try {
    await showFrostFormDialog(
      context: context,
      title: t.production.reference,
      submitLabel: t.common.save,
      controller: dialog,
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
            RangeFields(path: entry.audioPath, draft: range),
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
        dialog.errorSummary = null;
        try {
          final label = name.text.trim();
          if (label.isEmpty || (preset && words.text.trim().isEmpty)) {
            throw UserMessage(t.params.required);
          }
          final id = entry.engineId;
          if (preset &&
              ref
                  .read(settingsProvider)
                  .presets(id)
                  .any((s) => s.name == label)) {
            throw UserMessage(t.production.duplicate);
          }
          final part = range.required;
          final asset = await ref
              .read(assetLibraryContentProvider.notifier)
              .importReference(
                source: entry.audioPath,
                name: label,
                text: words.text.trim(),
                start: part.start,
                end: part.end,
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
          dialog.errorSummary = errorText(e);
          return false;
        }
      },
    );
  } finally {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in [name, role, words]) {
        c.dispose();
      }
      range.dispose();
      dialog.dispose();
    });
  }
}
