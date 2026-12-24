import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/guide/logic.dart' show voiceParams;
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';
import 'package:tts_studio/training/voice.dart' show baseModelName;

/// Everything a line needs to be spoken in one voice: the engine and its
/// parameters, with the preset, timing and role they were saved with.
class VoiceChoice {
  const VoiceChoice({
    required this.engine,
    required this.label,
    required this.params,
    this.preview,
    this.keepsTiming = false,
  });

  /// The voice [line] has.
  factory VoiceChoice.of(Line line, String label) => VoiceChoice(
    engine: line.engine,
    label: label,
    params: {
      ...line.params,
      '_mix': line.effects,
      if (line.style != null) '_style': line.style,
    },
    preview: line.take?.path,
  );

  final String engine;
  final String label;
  final Json params;

  /// A clip of the voice to listen to.
  final String? preview;

  /// Whether a line keeps its own timing settings with this voice.
  final bool keepsTiming;

  /// What is missing before the engine can speak with this voice.
  String? problem(EngineDescription? form) =>
      draftBlocker(engine, '-', engineValues(params), form);
}

/// Kinds of library entries that are LoRA models; the rest besides reference
/// audio are condition vectors and speaker embeddings.
const loraKinds = {'qwen3_voice', 'lora', 's2mel_lora'};

/// An entry of the voice library, with the engines that can speak it.
class LibraryVoice {
  const LibraryVoice(this.asset, this.engines, this.blocked);

  final AssetEntry asset;

  /// Ids of the engines that can use it now.
  final List<String> engines;

  /// Why no engine can use it, or null.
  final String? blocked;
}

/// What the voice menus offer besides presets.
class VoiceLibrary {
  const VoiceLibrary({
    required this.voices,
    required this.recordings,
    required this.names,
    required this.forms,
    required this.assets,
  });

  /// LoRA models, condition vectors and speaker embeddings.
  final List<LibraryVoice> voices;
  final List<LibraryVoice> recordings;

  /// Engine names by id.
  final Map<String, String> names;
  final Map<String, EngineDescription> forms;
  final List<AssetEntry> assets;

  String engineName(String id) => names[id] ?? id;

  AssetEntry? assetOf(Json params) {
    for (final value in params.values) {
      if (value is! String || value.isEmpty) continue;
      for (final asset in assets) {
        if (p.equals(asset.directory, value)) return asset;
      }
    }
    return null;
  }

  /// What to call the voice [params] make on [engine]: the preset, the
  /// library voice, or the engine's own voice.
  String label(String engine, Json params, {String? style}) {
    if (style != null && style.isNotEmpty) return style;
    final asset = assetOf(params);
    if (asset != null) return asset.name;
    final role = roleOf(engineValues(params));
    return role.isEmpty ? engineName(engine) : role;
  }

  String labelOf(Line line) =>
      label(line.engine, line.params, style: line.style);

  /// What pages show for a voice called [label]. The bare name of [engine]
  /// would read as a choice made while a LoRA model or reference audio is
  /// still to be chosen.
  String shown(String engine, String label) =>
      label == engineName(engine) &&
          (forms[engine]?.params.any((spec) => spec is AssetParam) ?? false)
      ? t.production.chooseVoice
      : label;

  String shownOf(Line line) => shown(line.engine, labelOf(line));

  /// [voice] on [engine]. Settings of the current voice stay when the engine
  /// does; another engine starts from its own defaults.
  VoiceChoice choose(LibraryVoice voice, String engine, [VoiceChoice? now]) {
    final asset = voice.asset;
    final specs = forms[engine]?.params ?? const <ParamSpec>[];
    final same = now?.engine == engine;
    var values = same ? engineValues(now!.params) : <String, Object?>{};
    final before = values;
    values = voiceParams(specs, values, [asset]);
    // A trained voice can need a recording beside it, as IndexTTS does.
    for (final spec in specs.whereType<AssetParam>()) {
      if (spec.required &&
          spec.visibleWhen == null &&
          values[spec.key] == null &&
          before[spec.key] != null) {
        values[spec.key] = before[spec.key];
      }
    }
    if (engine == 'qwen3tts') {
      for (final key in [
        'semantic_reference',
        'lora_scale',
        'ref_text',
        'continuation',
      ]) {
        values.remove(key);
      }
      if (asset.kind == 'reference') values['ref_text'] = asset.text ?? '';
    }
    return VoiceChoice(
      engine: engine,
      label: asset.name,
      params: requestParams(specs, values),
      preview: asset.previewPath,
      keepsTiming: true,
    );
  }
}

/// Names the LoRA model, reference audio or other entry in [params] that is
/// no longer on disk, or null when everything is there.
String? missingAsset(EngineDescription? form, Json params) {
  for (final spec
      in form?.params.whereType<AssetParam>() ?? const <AssetParam>[]) {
    if (params[spec.key] case final String path
        when path.isNotEmpty &&
            FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) {
      return t.production.assetGone(name: spec.title, path: path);
    }
  }
  return null;
}

final voiceLibraryProvider = Provider<VoiceLibrary>((ref) {
  final engines = ref.watch(installedEnginesProvider).value ?? const [];
  final models = ref.watch(engineModelsProvider).value ?? const [];
  final settings = ref.watch(settingsProvider);
  final assets =
      ref.watch(assetLibraryContentProvider).value?.assets ??
      const <AssetEntry>[];
  final forms = {
    for (final engine in engines)
      engine.id: ?ref.watch(engineFormProvider(engine.id)),
  };
  final names = {for (final engine in engines) engine.id: engine.name};
  // The model decides which trained voices fit; an engine that is not running
  // only knows it from its settings.
  String? modelOf(String id) =>
      forms[id]?.model ??
      models.where((m) => m.engineId == id).firstOrNull?.baseModel;
  LibraryVoice voice(AssetEntry asset) {
    final accepting = [
      for (final engine in engines)
        if (forms[engine.id]?.params.whereType<AssetParam>().any(
              (spec) => assetsFor([asset], spec.kinds, spec.family).isNotEmpty,
            ) ??
            false)
          engine,
    ];
    final fitting = [
      for (final engine in accepting)
        if (asset.model == null ||
            modelOf(engine.id) == null ||
            modelOf(engine.id) == asset.model)
          engine,
    ];
    final usable = [
      for (final engine in fitting)
        if (canSpeak(engine, models, settings)) engine.id,
    ];
    return LibraryVoice(
      asset,
      usable,
      usable.isNotEmpty
          ? null
          : asset.model == null
          ? t.production.noEngineFits
          : t.production.needsModel(name: baseModelName(asset.model!)),
    );
  }

  return VoiceLibrary(
    voices: [
      for (final asset in assets)
        if (asset.kind != 'reference') voice(asset),
    ],
    recordings: [
      for (final asset in assets)
        if (asset.kind == 'reference') voice(asset),
    ],
    names: names,
    forms: forms,
    assets: assets,
  );
});

/// The voice the synthesis page is set to.
VoiceChoice? synthesisVoice(Ref ref) {
  final draft = ref.read(draftProvider);
  final id = draft.engineId;
  if (id == null) return null;
  final library = ref.read(voiceLibraryProvider);
  final form = library.forms[id];
  final values = draft.paramsFor(id);
  if (id == 'qwen3tts' &&
      values['semantic_reference'] == true &&
      form != null &&
      !form.params.any((spec) => spec.key == 'semantic_reference')) {
    throw UserMessage(t.params.unsupportedReference);
  }
  return VoiceChoice(
    engine: id,
    label: library.label(id, values, style: values['_style'] as String?),
    params: {
      ...form == null
          ? engineValues(values)
          : requestParams(form.params, values),
      for (final key in ['_mix', '_style', '_role'])
        if (values[key] != null) key: values[key],
    },
    preview: values['_preview'] as String?,
  );
}

/// Reads the synthesis page's voice when it is chosen, for widgets.
final synthesisVoiceProvider = Provider<VoiceChoice? Function()>(
  (ref) =>
      () => synthesisVoice(ref),
);
