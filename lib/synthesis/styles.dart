import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/assets.dart';

String roleOf(Json values) {
  for (final key in [
    '_role',
    'voice',
    'speaker_embedding',
    'lora',
    'reference',
  ]) {
    if (values[key] case final String value when value.trim().isNotEmpty) {
      return key == '_role' ? value.trim() : p.basename(value);
    }
  }
  return '';
}

String styleLabel(Preset preset) {
  final role = preset.params['_role'];
  return role is String && role.isNotEmpty && role != preset.name
      ? '$role · ${preset.name}'
      : preset.name;
}

/// A preset is a complete replacement, including defaults introduced since it
/// was saved. Never use the active character's draft as a source of defaults.
({Json values, List<String> issues}) resolveStyle(
  String engine,
  Json input,
  EngineDescription? desc,
  List<AssetEntry> assets,
) {
  final clean = cleanStyle(engine, input);
  final specs = desc?.params;
  final values = specs == null
      ? clean
      : {
          ...requestParams(specs, clean),
          for (final key in ['_mix', '_role', '_preview'])
            if (clean[key] != null) key: clean[key],
        };
  final issues = <String>[];
  if (specs == null && engine == 'qwen3tts') {
    for (final key in ['voice', 'reference']) {
      if (values[key] case final String path when path.isNotEmpty) {
        if (!Directory(path).existsSync() &&
            !(key == 'reference' && File(path).existsSync())) {
          issues.add('$key: $path');
        }
      }
    }
  }
  if (engine == 'qwen3tts' &&
      clean['semantic_reference'] == true &&
      values['semantic_reference'] != true) {
    issues.add(t.params.unsupportedReference);
  }
  final full = specs == null ? values : withDefaults(specs, values);
  for (final spec in specs ?? const <ParamSpec>[]) {
    if (!spec.isVisible(full)) continue;
    final v = values[spec.key];
    if (spec is AssetParam && v is String && v.isNotEmpty) {
      final asset = assets.where((a) => p.equals(a.directory, v)).firstOrNull;
      final wav = spec.acceptsWav && p.extension(v).toLowerCase() == '.wav';
      if (wav && spec.key == 'reference' && File(v).existsSync()) {
        values['_preview'] ??= v;
      }
      if (asset == null
          ? !(wav ? File(v).existsSync() : Directory(v).existsSync())
          : !assetsFor([asset], spec.kinds, spec.family).contains(asset) ||
                (asset.model != null &&
                    desc?.model != null &&
                    asset.model != desc!.model) ||
                (asset.previewPath != null &&
                    asset.kind == 'reference' &&
                    !File(asset.previewPath!).existsSync())) {
        issues.add('${spec.title}: $v');
      }
      if (engine == 'qwen3tts' && spec.key == 'reference' && asset != null) {
        final words = asset.text?.trim() ?? '';
        if (words.isNotEmpty || values['semantic_reference'] != true) {
          values['ref_text'] = words;
        }
        values['_preview'] ??= asset.previewPath;
      }
    }
    final problem = validateValue(spec, v, full);
    if (problem != null) issues.add('${spec.title}: $problem');
  }
  if (engine == 'qwen3tts') {
    final joint = values['semantic_reference'] == true;
    if ((joint || (values['voice'] ?? '') == '') &&
        (values['reference'] ?? '') == '') {
      issues.add(t.production.reference);
    }
    if (joint && (values['ref_text'] ?? '').toString().trim().isEmpty) {
      issues.add(t.library.referenceText);
    }
  }
  if (values['_preview'] case final String clip when !File(clip).existsSync()) {
    issues.add('${t.params.preview}: $clip');
  }
  return (values: cleanStyle(engine, values), issues: issues);
}

/// Both entry points use the same repair dialog. Cancelling is side-effect free.
Future<Preset?> openStyle(
  WidgetRef ref,
  String engine,
  Preset preset, {
  bool edit = false,
  bool create = false,
}) async {
  final context = ref.context;
  try {
    final desc = ref.read(engineDescriptionProvider(engine));
    final assets = await ref.refresh(assetLibraryContentProvider.future);
    if (!context.mounted) return null;
    final state = resolveStyle(engine, preset.params, desc, assets.assets);
    if (!create && !edit && state.issues.isEmpty) {
      return Preset(
        name: preset.name,
        params: {...state.values, '_style': preset.name},
      );
    }
    if (desc == null && (edit || state.issues.isNotEmpty)) {
      throw UserMessage(
        '${state.issues.join(" / ")} · ${t.synthesis.engineNotReady}',
      );
    }
    var values = state.values;
    final role = TextEditingController(text: roleOf(values));
    final name = TextEditingController(text: preset.name);
    final l = t.production;
    Preset? saved;
    try {
      final ok = await showFrostFormDialog(
        context: context,
        title: create ? t.params.savePreset : '${l.relink} · ${preset.name}',
        submitLabel: t.common.save,
        sections: [
          FrostFormSection(
            children: [
              if (state.issues.isNotEmpty)
                FrostText(
                  '${l.missingStyle} · ${state.issues.join(" / ")}',
                  content: true,
                ),
              if (create)
                FrostTextField(
                  controller: name,
                  label: t.params.presetName,
                  autofocus: true,
                ),
              FrostTextField(controller: role, label: l.actor),
              StatefulBuilder(
                builder: (context, update) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FrostWrap(
                      children: [
                        if (values['_preview'] case final String clip) ...[
                          if (File(clip).existsSync())
                            AudioPreviewButton(path: clip),
                          FrostButton.plain(
                            label: t.common.restoreDefault,
                            onPressed: () =>
                                update(() => values.remove('_preview')),
                          ),
                        ],
                        FrostButton.plain(
                          label: l.audition,
                          onPressed: () async {
                            final file = await FilePicker.pickFile(
                              type: FileType.custom,
                              allowedExtensions: ['wav'],
                            );
                            if (context.mounted && file?.path != null) {
                              update(() => values['_preview'] = file!.path);
                            }
                          },
                        ),
                      ],
                    ),
                    if (desc != null && (!create || state.issues.isNotEmpty))
                      ParamForm(
                        specs: desc.params,
                        groups: desc.groups,
                        values: withDefaults(desc.params, values),
                        onChanged: (key, v) => update(() {
                          final mix = values['_mix'];
                          // Repairing a moved voice is not a change of character.
                          if (key == 'voice' &&
                              v != '' &&
                              state.issues.isNotEmpty &&
                              (values['voice'] ?? '') != '') {
                            values['voice'] = v;
                          } else {
                            values = changeStyle(engine, values, key, v);
                          }
                          if (mix != null) values['_mix'] = mix;
                        }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
        onSubmit: () async {
          final label = name.text.trim();
          final settings = ref.read(settingsProvider);
          final presets = settings.presets(engine);
          if (label.isEmpty ||
              (create && presets.any((p) => p.name == label))) {
            FrostToast.error(label.isEmpty ? t.params.required : l.duplicate);
            return false;
          }
          final next = resolveStyle(engine, values, desc, assets.assets);
          if (next.issues.isNotEmpty) {
            FrostToast.error(next.issues.join(' / '));
            return false;
          }
          final params = next.values..remove('_role');
          if (role.text.trim().isNotEmpty) params['_role'] = role.text.trim();
          saved = Preset(name: label, params: params);
          await ref
              .read(settingsProvider.notifier)
              .save(
                settings.withPresets(engine, [
                  for (final p in presets)
                    if (p.name != label) p,
                  saved!,
                ]),
              );
          return true;
        },
      );
      if (!ok || !context.mounted) return null;
      FrostToast.success(
        create
            ? t.params.presetSaved(name: saved!.name)
            : t.params.presetUpdated(name: saved!.name),
      );
      return Preset(
        name: saved!.name,
        params: {...saved!.params, '_style': saved!.name},
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        role.dispose();
        name.dispose();
      });
    }
  } catch (error) {
    FrostToast.error(errorText(error));
    return null;
  }
}
