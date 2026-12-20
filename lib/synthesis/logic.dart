import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;

part 'logic.g.dart';

@immutable
class SynthesisDraft {
  const SynthesisDraft({this.engineId, this.text = '', this.params = const {}});

  final String? engineId;
  final String text;

  /// Edited parameter values per engine; keys absent here use the default.
  final Map<String, Json> params;

  Json paramsFor(String engineId) => params[engineId] ?? const {};

  factory SynthesisDraft.fromJson(Object? value) {
    final json = jsonObject(value);
    return SynthesisDraft(
      engineId: json['engine'] as String?,
      text: json['text'] as String? ?? '',
      params: jsonObject(json['params'])
          .map((k, v) => MapEntry(k, jsonObject(v))),
    );
  }

  Json toJson() => {'engine': engineId, 'text': text, 'params': params};

  SynthesisDraft copyWith({
    String? engineId,
    String? text,
    Map<String, Json>? params,
  }) => SynthesisDraft(
    engineId: engineId ?? this.engineId,
    text: text ?? this.text,
    params: params ?? this.params,
  );
}

/// The manual synthesis form, persisted across launches.
@Riverpod(keepAlive: true)
class Draft extends _$Draft {
  static const _key = 'synthesisDraft';
  Timer? _saveTimer;

  @override
  SynthesisDraft build() {
    ref.onDispose(() => _saveTimer?.cancel());
    // An engine that just became ready replaces a selected engine that is not
    // running, so starting an engine elsewhere makes it usable here at once.
    ref.listen(engineStatesProvider, (previous, next) {
      if (isRunning(next[state.engineId])) return;
      for (final MapEntry(:key, :value) in next.entries) {
        if (value.phase == core.EnginePhase.ready &&
            previous?[key]?.phase != core.EnginePhase.ready) {
          selectEngine(key);
          return;
        }
      }
    });
    unawaited(_load());
    return const SynthesisDraft();
  }

  Future<void> _load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (saved == null || !ref.mounted) return;
    try {
      final loaded = SynthesisDraft.fromJson(jsonDecode(saved));
      // Edits made before loading finished win over the saved draft.
      state = SynthesisDraft(
        engineId: state.engineId ?? loaded.engineId,
        text: state.text.isEmpty ? loaded.text : state.text,
        params: {...loaded.params, ...state.params},
      );
    } on FormatException {
      // A corrupt draft is discarded.
    }
  }

  void _persist() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(state.toJson()));
    });
  }

  void _set(SynthesisDraft next) {
    state = next;
    _persist();
  }

  void selectEngine(String id) => _set(state.copyWith(engineId: id));
  void setText(String text) => _set(state.copyWith(text: text));

  void setParam(String engineId, String key, Object? value) {
    final previous = state.paramsFor(engineId);
    final next = {...previous, key: value};
    if (engineId == 'qwen3tts' && previous[key] != value) {
      if (key == 'voice') {
        next.remove('semantic_reference');
        next.remove('lora_scale');
      }
      if (key == 'voice' || key == 'semantic_reference') {
        next.remove('reference');
        next.remove('continuation');
      }
      if (key == 'voice' || key == 'semantic_reference' || key == 'reference') {
        next.remove('ref_text');
      }
    }
    replaceParams(engineId, next);
  }

  void replaceParams(String engineId, Json values) {
    final next = {...values};
    if (engineId == 'qwen3tts' &&
        (next['voice'] ?? '') != '' &&
        next['semantic_reference'] != true) {
      next.remove('reference');
      next.remove('ref_text');
    }
    _set(state.copyWith(params: {...state.params, engineId: next}));
  }
}

sealed class GenerationState {
  const GenerationState();
}

class GenerationIdle extends GenerationState {
  const GenerationIdle();
}

class GenerationRunning extends GenerationState {
  const GenerationRunning(
    this.requestId,
    this.startedAt, {
    this.cancelling = false,
  });
  final String requestId;
  final DateTime startedAt;

  /// Cancel was requested; the request is still waiting for the engine to stop.
  final bool cancelling;
}

class GenerationFailed extends GenerationState {
  const GenerationFailed(this.message);
  final String message;
}

@Riverpod(keepAlive: true)
class Generation extends _$Generation {
  @override
  GenerationState build() => const GenerationIdle();

  static final _random = Random.secure();

  /// Generates from the current draft. A failed request is never retried
  /// automatically; `run` again to retry.
  Future<void> run() async {
    if (state is GenerationRunning) return;
    final draft = ref.read(draftProvider);
    final engineId = draft.engineId;
    if (engineId == null) return;
    final requestId = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    state = GenerationRunning(requestId, DateTime.now());
    try {
      final description = ref.read(engineDescriptionProvider(engineId));
      final edited = draft.paramsFor(engineId);
      final outcome = await core.synthesize(
        requestId: requestId,
        engineId: engineId,
        text: draft.text,
        paramsJson: jsonEncode(
          description == null
              ? edited
              : requestParams(description.params, edited),
        ),
      );
      if (!ref.mounted) return;
      state = const GenerationIdle();
      final entry = outcome.entry;
      if (entry == null) return;
      ref.read(historyProvider.notifier).add(entry);
      unawaited(ref.read(playbackProvider.notifier).play(entry.audioPath));
    } catch (error) {
      if (ref.mounted) state = GenerationFailed(errorText(error));
    }
  }

  /// Cancels the running request. It leaves the queue at once, or the engine
  /// stops at its next cancellation point.
  void cancel() {
    final current = state;
    if (current is! GenerationRunning || current.cancelling) return;
    state = GenerationRunning(
      current.requestId,
      current.startedAt,
      cancelling: true,
    );
    core.cancelSynthesis(requestId: current.requestId);
  }

  void dismiss() {
    if (state is GenerationFailed) state = const GenerationIdle();
  }
}

/// Bridge errors arrive as `AnyhowException`; show only their message.
/// The bridge formats errors with their backtrace when one was captured;
/// users only see the message.
String errorText(Object error) {
  var text = error.toString();
  const prefix = 'AnyhowException(';
  if (text.startsWith(prefix) && text.endsWith(')')) {
    text = text.substring(prefix.length, text.length - 1);
  }
  final backtrace = text.indexOf('Stack backtrace:');
  if (backtrace >= 0) text = text.substring(0, backtrace);
  return text.trim();
}
