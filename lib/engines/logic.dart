import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;

part 'logic.g.dart';

@Riverpod(keepAlive: true)
class InstalledEngines extends _$InstalledEngines {
  @override
  Future<List<EngineManifest>> build() async {
    final list = jsonDecode(await core.installedEnginesJson()) as List;
    return list.map(EngineManifest.fromJson).toList();
  }

  Future<List<String>> rescan() async {
    final problems = await core.rescanEngines();
    ref.invalidateSelf();
    return problems;
  }
}

@Riverpod(keepAlive: true)
class EngineStates extends _$EngineStates {
  @override
  Map<String, core.EngineSnapshot> build() {
    final subscription = core.watchEngines().listen(
      (snapshot) => state = {...state, snapshot.id: snapshot},
    );
    ref.onDispose(subscription.cancel);
    unawaited(
      core.engineSnapshots().then((initial) {
        // Stream events received meanwhile are newer than the initial list.
        if (ref.mounted) state = {for (final s in initial) s.id: s, ...state};
      }),
    );
    return const {};
  }

  Future<void> start(String id) => core.startEngine(id: id);
  Future<void> stop(String id) => core.stopEngine(id: id);

  /// Completes with the state of an engine that was asked to start, once it
  /// is ready or has stopped again. The snapshots arrive as a stream, some of
  /// them after the start call has returned.
  Future<core.EngineSnapshot?> settled(String id) async {
    while (ref.mounted) {
      final snapshot = state[id];
      switch (snapshot?.phase) {
        case core.EnginePhase.starting || core.EnginePhase.stopping:
        case core.EnginePhase.ready when snapshot!.descriptionJson == null:
          await Future<void>.delayed(const Duration(milliseconds: 100));
        default:
          return snapshot;
      }
    }
    return null;
  }
}

@riverpod
core.EngineSnapshot? engineState(Ref ref, String id) =>
    ref.watch(engineStatesProvider.select((states) => states[id]));

@riverpod
EngineDescription? engineDescription(Ref ref, String id) {
  final json = ref.watch(
    engineStatesProvider.select((states) => states[id]?.descriptionJson),
  );
  return json == null ? null : EngineDescription.fromJson(jsonDecode(json));
}

@riverpod
EngineManifest? engineManifest(Ref ref, String id) => ref
    .watch(installedEnginesProvider)
    .value
    ?.where((engine) => engine.id == id)
    .firstOrNull;
