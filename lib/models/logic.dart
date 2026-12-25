import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart' show FrostToast;
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/src/rust/api/models.dart' as core;
import 'package:tts_studio/src/rust/api/quality.dart' as quality;
import 'package:tts_studio/training/entry.dart' show baseModelName;

part 'logic.g.dart';

/// Text keyed by language in the interface language.
String localized(String json) =>
    LocalizedText.parse(jsonDecode(json))?.text ?? '';

/// Name of a download source, or the id itself when it is unknown.
String sourceName(String id) {
  for (final source in core.downloadSources()) {
    if (source.id == id) return localized(source.nameJson);
  }
  return id;
}

/// The downloadable base models and the state of each installation.
@Riverpod(keepAlive: true)
class Models extends _$Models {
  final _newer = <String, core.ModelEntry>{};

  @override
  Future<List<core.ModelEntry>> build() async {
    _newer.clear();
    final subscription = core.watchModels().listen(_update);
    ref.onDispose(subscription.cancel);
    final models = await core.listModels();
    // Events that arrived meanwhile are newer than the list.
    return [for (final model in models) _newer[model.id] ?? model];
  }

  Future<void> reload() async {
    final models = await core.listModels();
    if (!ref.mounted) return;
    state = AsyncData(models);
    ref.invalidate(engineModelsProvider);
  }

  void _update(core.ModelEntry entry) {
    _newer[entry.id] = entry;
    final current = state.value;
    if (current == null) return;
    final before = current.where((m) => m.id == entry.id).firstOrNull;
    if (before == null) return;
    state = AsyncData([
      for (final model in current) model.id == entry.id ? entry : model,
    ]);
    if (entry.phase == core.ModelPhase.installed &&
        before.phase != core.ModelPhase.installed) {
      unawaited(_installed(entry));
    }
  }

  /// Makes an engine without a usable model use the one that was installed.
  Future<void> _installed(core.ModelEntry entry) async {
    // The guide shows it itself, where a notice would cover its buttons.
    if (!ref.read(guideProvider).active) {
      FrostToast.success(t.models.installed(name: entry.name));
    }
    try {
      final current = (await core.engineModels())
          .where((model) => model.engineId == entry.engineId)
          .firstOrNull;
      if (current != null &&
          current.problem != null &&
          !p.equals(current.path, entry.path)) {
        await ref
            .read(engineModelsProvider.notifier)
            .use(current.engineId, current.setting, entry.path);
      }
    } catch (error) {
      FrostToast.error(errorText(error));
    }
    if (ref.mounted) ref.invalidate(engineModelsProvider);
  }

  Future<void> install(String id) => core.installModel(id: id);
  Future<void> pause(String id) => core.pauseModel(id: id);
  Future<void> cancel(String id) => core.cancelModel(id: id);
}

/// The optional model that checks what dubbing recordings say. No engine uses
/// it, so it is not among the base models.
@Riverpod(keepAlive: true)
class SpeechModel extends _$SpeechModel {
  static const _askedKey = 'studio.qc.asked';
  core.ModelEntry? _newer;

  @override
  Future<core.ModelEntry> build() async {
    _newer = null;
    // Its own events carry no engine.
    final subscription = core
        .watchModels()
        .where((entry) => entry.engineId.isEmpty)
        .listen(_update);
    ref.onDispose(subscription.cancel);
    return _read();
  }

  Future<core.ModelEntry> _read() async {
    final model = await quality.speechModel();
    final current = _newer ?? model;
    if (current.phase == core.ModelPhase.installed) unawaited(remember());
    return current;
  }

  /// Looks at the model folder again, where the user can have put or removed
  /// the files.
  Future<void> reload() async {
    await future;
    _newer = null;
    final current = await _read();
    if (ref.mounted) state = AsyncData(current);
  }

  void _update(core.ModelEntry entry) {
    _newer = entry;
    final before = state.value;
    if (before == null) return;
    state = AsyncData(entry);
    if (entry.phase == core.ModelPhase.installed &&
        before.phase != core.ModelPhase.installed) {
      unawaited(remember());
      FrostToast.success(t.models.speechInstalled);
    }
  }

  /// Whether the user was offered the download or had the model before; it is
  /// offered only once.
  Future<bool> asked() async =>
      (await SharedPreferences.getInstance()).getBool(_askedKey) ?? false;

  Future<void> remember() async =>
      (await SharedPreferences.getInstance()).setBool(_askedKey, true);

  Future<void> install() async {
    await remember();
    await core.installModel(id: (await future).id);
  }

  Future<void> pause() async => core.pauseModel(id: (await future).id);
  Future<void> delete() => quality.deleteSpeechModel();
}

/// The model file each engine is set to, and whether it can load it.
@Riverpod(keepAlive: true)
class EngineModels extends _$EngineModels {
  @override
  Future<List<core.EngineModel>> build() {
    ref.watch(installedEnginesProvider);
    ref.watch(
      settingsProvider.select((s) => jsonEncode(s.toJson()['engines'])),
    );
    // The core reads the saved settings, which follow the ones on screen.
    return ref
        .read(settingsProvider.notifier)
        .saved
        .then((_) => core.engineModels());
  }

  /// Sets the model file of an engine. Paths inside the Studio folder are
  /// stored relative to it, so the folder can move.
  Future<void> use(String engineId, String setting, String path) async {
    final root = ref.read(startupProvider).requireValue.studioDir;
    final value = p.isWithin(root, path)
        ? p.relative(path, from: root).replaceAll(r'\', '/')
        : path;
    if (isRunning(ref.read(engineStatesProvider)[engineId])) {
      ref.read(outdatedEnginesProvider.notifier).add(engineId);
    }
    await ref.read(settingsProvider.notifier).update((settings) {
      final config = settings.engine(engineId);
      return settings.withEngine(
        engineId,
        config.copyWith(settings: {...config.settings, setting: value}),
      );
    });
  }
}

/// Running engines that still hold the model they were started with.
class OutdatedEngines extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.listen(engineStatesProvider, (_, states) {
      final kept = {
        for (final id in state)
          if (isRunning(states[id])) id,
      };
      if (kept.length != state.length) state = kept;
    });
    return const {};
  }

  void add(String id) => state = {...state, id};
}

final outdatedEnginesProvider = NotifierProvider<OutdatedEngines, Set<String>>(
  OutdatedEngines.new,
);

/// What to call the model an engine is set to: by its name, saying so when the
/// user chose the file.
String currentModelName(core.EngineModel engine, List<core.ModelEntry> models) {
  for (final model in models) {
    if (p.equals(model.path, engine.path)) return model.name;
  }
  final base = engine.baseModel;
  return t.models.userFile(
    name: base == null ? p.basename(engine.path) : baseModelName(base),
  );
}

/// Whether [engine] can speak with the settings it has. One that takes no
/// model file, or is a service of its own, always counts.
bool canSpeak(
  EngineManifest engine,
  List<core.EngineModel> models,
  StudioSettings settings,
) =>
    settings.engine(engine.id).mode == EngineMode.external ||
    !models.any((m) => m.engineId == engine.id && m.problem != null);

/// The engine to speak with instead of [current], or null to keep it: a
/// missing or unusable choice gives way to the first engine that can speak.
@riverpod
String? betterEngine(Ref ref, String? current) {
  final engines = ref.watch(installedEnginesProvider).value;
  final models = ref.watch(engineModelsProvider).value;
  if (engines == null || engines.isEmpty || models == null) return null;
  final settings = ref.watch(settingsProvider);
  final chosen = engines.where((e) => e.id == current).firstOrNull;
  if (chosen != null && canSpeak(chosen, models, settings)) return null;
  final usable = [
    for (final engine in engines)
      if (canSpeak(engine, models, settings)) engine.id,
  ];
  // Several can speak: rather one that knows the user's own language, once
  // the languages are known.
  final known = ref.watch(modelsProvider);
  if (known.isLoading && !known.hasValue) return null;
  final language = LocaleSettings.currentLocale.languageCode;
  final fluent = known.value
      ?.where(
        (model) =>
            model.languages.contains(language) &&
            usable.contains(model.engineId),
      )
      .firstOrNull;
  return fluent?.engineId ??
      usable.firstOrNull ??
      (chosen == null ? engines.first.id : null);
}

/// Whether nothing can speak yet: no engine has a usable model, and none is
/// connected to a service that brings its own. Null while unknown.
@riverpod
bool? needsModel(Ref ref) {
  final models = ref.watch(engineModelsProvider).value;
  final engines = ref.watch(installedEnginesProvider).value;
  if (models == null || engines == null) return null;
  final settings = ref.watch(settingsProvider);
  return models.isNotEmpty &&
      models.every((model) => model.problem != null) &&
      !engines.any((e) => settings.engine(e.id).mode == EngineMode.external);
}
