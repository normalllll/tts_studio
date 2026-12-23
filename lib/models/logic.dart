import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart' show FrostToast;
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/src/rust/api/models.dart' as core;
import 'package:tts_studio/synthesis/logic.dart' show errorText;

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
    state = AsyncData([
      for (final model in current) model.id == entry.id ? entry : model,
    ]);
    if (entry.phase == core.ModelPhase.installed &&
        before?.phase != core.ModelPhase.installed) {
      unawaited(_installed(entry));
    }
  }

  /// Makes an engine without a usable model use the one that was installed.
  Future<void> _installed(core.ModelEntry entry) async {
    FrostToast.success(t.models.installed(name: entry.name));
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
