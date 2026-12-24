import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart' show StringCharacters, immutable;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/studio.dart' show HistoryEntry;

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
          .map((k, v) => MapEntry(k, cleanStyle(k, jsonObject(v)))),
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
  var _loaded = false;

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
    ref
      ..listen(engineModelsProvider, (_, _) => _useWorkingEngine())
      // Installations report progress here often; only the first list counts.
      ..listen(modelsProvider, (previous, next) {
        if (next.hasValue && previous?.hasValue != true) _useWorkingEngine();
      });
    unawaited(_load());
    return const SynthesisDraft();
  }

  Future<void> _load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (!ref.mounted) return;
    _loaded = true;
    if (saved == null) return _useWorkingEngine();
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
    _useWorkingEngine();
  }

  /// Moves on from an engine without a usable model to one that has it. Runs
  /// when the models change, so choosing another engine on purpose holds.
  void _useWorkingEngine() {
    if (!_loaded || isRunning(ref.read(engineStatesProvider)[state.engineId])) {
      return;
    }
    final better = ref.read(betterEngineProvider(state.engineId));
    if (better != null) selectEngine(better);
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
    replaceParams(
      engineId,
      changeStyle(engineId, state.paramsFor(engineId), key, value),
    );
  }

  void replaceParams(String engineId, Json values) {
    final next = cleanStyle(engineId, values);
    _set(state.copyWith(params: {...state.params, engineId: next}));
  }
}

/// Why [text] cannot be spoken with [params], or null when it can. The
/// parameters are checked as far as [description] is known.
String? draftBlocker(
  String engineId,
  String text,
  Json params,
  EngineDescription? description,
) {
  if (text.trim().isEmpty) return t.synthesis.enterText;
  if (description == null) return null;
  final values = withDefaults(description.params, params);
  if (engineId == 'qwen3tts' &&
      params['semantic_reference'] == true &&
      !values.containsKey('semantic_reference')) {
    return t.params.unsupportedReference;
  }
  final limit = description.maxTextChars;
  if (limit != null && text.characters.length > limit) {
    return t.synthesis.overLimit(n: limit);
  }
  final invalid = [
    for (final spec in description.params)
      if (validateValue(spec, values[spec.key], values) != null) spec.title,
  ];
  return invalid.isEmpty
      ? null
      : t.synthesis.completeParams(names: invalid.join(t.common.listSeparator));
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
    this.loading,
    this.text,
    this.cancelling = false,
  });
  final String requestId;
  final DateTime startedAt;

  /// What is being spoken; null when an engine is only being made ready.
  final String? text;

  /// The engine being loaded first; null once it speaks.
  final String? loading;

  /// Cancel was requested; the request is still waiting for the engine to stop.
  final bool cancelling;
}

class GenerationFailed extends GenerationState {
  const GenerationFailed(
    this.engineId,
    this.message, {
    this.problem,
    this.text,
    this.seen = false,
  });
  final String engineId;
  final String message;

  /// Whether the user put the message away; the result that failed keeps its
  /// place until the next one.
  final bool seen;

  /// The failure when it is a known one.
  final Problem? problem;

  /// What was to be spoken.
  final String? text;
}

@Riverpod(keepAlive: true)
class Generation extends _$Generation {
  @override
  GenerationState build() => const GenerationIdle();

  static final _random = Random.secure();

  bool get _cancelling => switch (state) {
    GenerationRunning(:final cancelling) => cancelling,
    _ => false,
  };

  void _fail(String engineId, Object error) {
    if (!ref.mounted) return;
    state = GenerationFailed(
      engineId,
      errorText(error),
      problem: error is Problem && error.code != ProblemCode.other
          ? error
          : null,
      text: switch (state) {
        GenerationRunning(:final text) => text,
        _ => null,
      },
    );
  }

  /// Gets an engine ready to speak: it is started when it is not running, and
  /// restarted when it still holds another model than the one it is set to.
  /// Returns its description, or null when that failed or was cancelled.
  /// [text] is what it is to speak next, if anything.
  Future<EngineDescription?> load(String id, {String? text}) async {
    if (state is GenerationRunning) return null;
    final engines = ref.read(engineStatesProvider.notifier);
    final outdated = ref.read(outdatedEnginesProvider).contains(id);
    final ready = ref.read(engineDescriptionProvider(id));
    if (!outdated && ready != null) return ready;
    state = GenerationRunning('', DateTime.now(), loading: id, text: text);
    try {
      if (outdated) await engines.stop(id);
      if (ref.read(engineStatesProvider)[id]?.phase ==
          core.EnginePhase.stopping) {
        await engines.settled(id);
      }
      if (_cancelling) return _cancelled();
      if (!isRunning(ref.read(engineStatesProvider)[id])) {
        await engines.start(id);
      }
      if (_cancelling) await engines.stop(id);
      final snapshot = await engines.settled(id);
      if (!ref.mounted) return null;
      if (_cancelling) return _cancelled();
      final description = snapshot?.descriptionJson;
      if (snapshot?.phase != core.EnginePhase.ready || description == null) {
        final problem = snapshot?.problem;
        _fail(id, problem ?? snapshot?.message ?? 'the engine is not ready');
        return null;
      }
      if (text == null) state = const GenerationIdle();
      return EngineDescription.fromJson(jsonDecode(description));
    } catch (error) {
      if (ref.mounted && _cancelling) return _cancelled();
      _fail(id, error);
      return null;
    }
  }

  Null _cancelled() {
    state = const GenerationIdle();
    return null;
  }

  /// Generates from the current draft, loading its engine first when needed.
  /// A failed request is never retried automatically; `run` again to retry.
  /// Returns the result, or null.
  Future<HistoryEntry?> run() async {
    final engineId = ref.read(draftProvider).engineId;
    if (engineId == null || state is GenerationRunning) return null;
    final description = await load(
      engineId,
      text: ref.read(draftProvider).text,
    );
    if (description == null || !ref.mounted) return null;
    final draft = ref.read(draftProvider);
    final edited = draft.paramsFor(engineId);
    // Loading can take minutes, and the engine knows its parameters best.
    final blocker = draftBlocker(engineId, draft.text, edited, description);
    if (blocker != null) {
      _fail(engineId, UserMessage(blocker));
      return null;
    }
    final requestId = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    state = GenerationRunning(requestId, DateTime.now(), text: draft.text);
    try {
      final outcome = await core.synthesize(
        requestId: requestId,
        engineId: engineId,
        text: draft.text,
        paramsJson: jsonEncode(requestParams(description.params, edited)),
      );
      if (!ref.mounted) return null;
      state = const GenerationIdle();
      final entry = outcome.entry;
      if (entry == null) return null;
      ref.read(historyProvider.notifier).add(entry);
      unawaited(ref.read(playbackProvider.notifier).play(entry.audioPath));
      return entry;
    } catch (error) {
      _fail(engineId, error);
    }
    return null;
  }

  /// Cancels the running request. It leaves the queue at once, or the engine
  /// stops at its next cancellation point; an engine still loading is stopped.
  void cancel() {
    final current = state;
    if (current is! GenerationRunning || current.cancelling) return;
    state = GenerationRunning(
      current.requestId,
      current.startedAt,
      loading: current.loading,
      text: current.text,
      cancelling: true,
    );
    if (current.loading case final engine?) {
      // Not started yet: `load` notices before and after it starts it.
      if (isRunning(ref.read(engineStatesProvider)[engine])) {
        unawaited(
          ref
              .read(engineStatesProvider.notifier)
              .stop(engine)
              .catchError((_) {}),
        );
      }
    } else {
      core.cancelSynthesis(requestId: current.requestId);
    }
  }

  void acknowledge() {
    if (state case GenerationFailed(
      :final engineId,
      :final message,
      :final problem,
      :final text,
    )) {
      state = GenerationFailed(
        engineId,
        message,
        problem: problem,
        text: text,
        seen: true,
      );
    }
  }

  void dismiss() {
    if (state is GenerationFailed) state = const GenerationIdle();
  }
}
