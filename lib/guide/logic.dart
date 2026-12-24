import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/models.dart' as core;

/// What the engine speaks with: a LoRA model, or reference audio alone.
enum GuidePurpose { trained, recording }

/// The choices made in the guide, kept across launches because a model can
/// take longer to install than one session.
@immutable
class GuideState {
  const GuideState({
    this.active = false,
    this.done = false,
    this.purpose,
    this.base,
    this.voice,
    this.reference,
  });

  /// Whether the guide takes the place of the synthesis page.
  final bool active;

  /// Finished or skipped; it no longer opens by itself.
  final bool done;
  final GuidePurpose? purpose;

  /// Base model identifier.
  final String? base;

  /// Asset ids of the LoRA model and the reference audio.
  final String? voice;
  final String? reference;

  factory GuideState.fromJson(Object? value) {
    final json = jsonObject(value);
    return GuideState(
      active: json['active'] == true,
      done: json['done'] == true,
      purpose: GuidePurpose.values.asNameMap()[json['purpose']],
      base: json['base'] as String?,
      voice: json['voice'] as String?,
      reference: json['reference'] as String?,
    );
  }

  Json toJson() => {
    'active': active,
    'done': done,
    'purpose': purpose?.name,
    'base': base,
    'voice': voice,
    'reference': reference,
  };
}

class GuideController extends Notifier<GuideState> {
  static const _key = 'guide';

  /// Choices made before the saved ones were read win over them.
  var _touched = false;
  var _loaded = false;

  @override
  GuideState build() {
    ref.listen(needsModelProvider, (_, _) => _openWhenNeeded());
    unawaited(_load());
    return const GuideState();
  }

  Future<void> _load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (!ref.mounted) return;
    _loaded = true;
    if (saved != null && !_touched) {
      try {
        state = GuideState.fromJson(jsonDecode(saved));
      } on FormatException {
        // A corrupt record starts the guide over.
      }
    }
    _openWhenNeeded();
  }

  /// A user without a usable model sees the guide once.
  void _openWhenNeeded() {
    if (!_loaded || state.active || state.done) return;
    if (ref.read(needsModelProvider) == true) {
      _set(const GuideState(active: true));
    }
  }

  void _set(GuideState next) {
    _touched = true;
    state = next;
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setString(_key, jsonEncode(next.toJson())),
      ),
    );
  }

  void open() => _set(const GuideState(active: true, done: true));

  /// Finishes or skips the guide.
  void close() => _set(const GuideState(done: true));

  void choosePurpose(GuidePurpose purpose) => _set(
    GuideState(
      active: true,
      done: state.done,
      purpose: purpose,
      base: state.base,
      voice: state.voice,
      reference: state.reference,
    ),
  );

  /// A LoRA model stays chosen only with the model it was trained on.
  void chooseBase(String base) => _set(
    GuideState(
      active: true,
      done: state.done,
      purpose: state.purpose,
      base: base,
      voice: base == state.base ? state.voice : null,
      reference: state.reference,
    ),
  );

  /// The files of a LoRA model also tell its base model.
  void chooseVoice(AssetEntry voice) => _set(
    GuideState(
      active: true,
      done: state.done,
      purpose: GuidePurpose.trained,
      base: voice.model ?? state.base,
      voice: voice.id,
      reference: state.reference,
    ),
  );

  void chooseReference(String id) => _set(
    GuideState(
      active: true,
      done: state.done,
      purpose: state.purpose,
      base: state.base,
      voice: state.voice,
      reference: id,
    ),
  );
}

final guideProvider = NotifierProvider<GuideController, GuideState>(
  GuideController.new,
);

/// The engine that runs [base].
String? engineFor(
  String? base,
  List<core.EngineModel> engines,
  List<core.ModelEntry> models,
) =>
    engines.where((e) => e.baseModel == base).firstOrNull?.engineId ??
    models.where((m) => m.baseModel == base).firstOrNull?.engineId;

/// The engine setting that holds a usable [base] model now or after switching
/// to [path], which is null when it is already set.
typedef GuideModel = ({core.EngineModel engine, String? path});

/// How [base] can be used, or null while it is not installed.
GuideModel? modelFor(
  String? base,
  List<core.EngineModel> engines,
  List<core.ModelEntry> models,
) {
  if (base == null) return null;
  for (final engine in engines) {
    if (engine.baseModel == base) return (engine: engine, path: null);
  }
  for (final model in models) {
    if (model.baseModel != base || model.phase != core.ModelPhase.installed) {
      continue;
    }
    final engine = engines
        .where((engine) => engine.engineId == model.engineId)
        .firstOrNull;
    if (engine != null) return (engine: engine, path: model.path);
  }
  return null;
}

/// What the guide has so far, read from the disk rather than remembered.
@immutable
class GuideProgress {
  const GuideProgress({
    required this.model,
    required this.voice,
    required this.reference,
    required this.needsReference,
    required this.purpose,
    required this.zeroShot,
  });

  final GuideModel? model;
  final AssetEntry? voice;
  final AssetEntry? reference;

  /// Whether reference audio is needed, alone or beside the LoRA model.
  final bool needsReference;
  final GuidePurpose purpose;

  /// Whether the model can speak with reference audio alone.
  final bool zeroShot;

  bool get voiceDone => switch (purpose) {
    GuidePurpose.trained =>
      voice != null && (!needsReference || reference != null),
    GuidePurpose.recording => reference != null,
  };
}

final guideProgressProvider = Provider<GuideProgress>((ref) {
  final guide = ref.watch(guideProvider);
  final assets =
      ref.watch(assetLibraryContentProvider).value?.assets ?? const [];
  AssetEntry? find(String? id) =>
      assets.where((asset) => asset.id == id).firstOrNull;
  final engines =
      ref.watch(engineModelsProvider).value ?? const <core.EngineModel>[];
  final models = ref.watch(modelsProvider).value ?? const <core.ModelEntry>[];
  final engine = engineFor(guide.base, engines, models);
  final specs = engine == null
      ? const <ParamSpec>[]
      : ref.watch(engineFormProvider(engine))?.params ?? const <ParamSpec>[];
  final purpose = specs.zeroShot && guide.purpose == GuidePurpose.recording
      ? GuidePurpose.recording
      : GuidePurpose.trained;
  return GuideProgress(
    purpose: purpose,
    zeroShot: specs.zeroShot,
    model: modelFor(guide.base, engines, models),
    voice: purpose == GuidePurpose.trained ? find(guide.voice) : null,
    reference: find(guide.reference),
    needsReference:
        purpose == GuidePurpose.recording || specs.alwaysNeedsReference,
  );
});

/// The voices in the library trained on [base].
List<AssetEntry> trainedVoices(List<AssetEntry> assets, String? base) => [
  for (final asset in assets)
    if (asset.kind != 'reference' && (base == null || asset.model == base))
      asset,
];

/// The parameter values that make an engine speak with [voices]: each goes to
/// the first parameter that accepts it, and other voices are cleared.
Json voiceParams(List<ParamSpec> specs, Json current, List<AssetEntry> voices) {
  final values = {...current};
  final assets = specs.whereType<AssetParam>().toList();
  for (final spec in assets) {
    values.remove(spec.key);
  }
  for (final voice in voices) {
    final spec = assets
        .where(
          (spec) =>
              spec.kinds.contains(voice.kind) &&
              (spec.family == null ||
                  voice.family == null ||
                  spec.family == voice.family) &&
              !values.containsKey(spec.key),
        )
        .firstOrNull;
    if (spec != null) values[spec.key] = voice.directory;
  }
  return values;
}

/// Whether the engine of [base] speaks only Japanese, which decides the sample.
bool speaksOnlyJapanese(String base) => base.startsWith('irodori');
