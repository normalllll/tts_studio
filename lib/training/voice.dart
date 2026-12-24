import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart';

/// Name of a base model for users.
String baseModelName(String id) =>
    baseModels().where((base) => base.id == id).firstOrNull?.name ?? id;

/// Which save of a run it is, such as "step 2500"; empty when unknown.
String stageText(TrainingItem item) {
  final n = item.number?.toString() ?? '';
  return switch (item.stage) {
    TrainingStage.saved => t.training.saved,
    TrainingStage.final_ => t.training.finalStage,
    // A run can keep several, told apart by their steps.
    TrainingStage.best =>
      n.isEmpty ? t.training.best : t.training.bestStep(n: n),
    TrainingStage.step => t.training.step(n: n),
    TrainingStage.epoch => t.training.epoch(n: n),
    TrainingStage.other => '',
  };
}

/// The rows of a scan. Results of one run get their stage in the name, so
/// they stay apart in the library. The recommended one is ticked when there is
/// one run only; among several, only the user knows which one is wanted.
List<Voice> voicesOf(List<TrainingItem> items) {
  final counts = <String, int>{};
  for (final item in items) {
    counts[item.group] = (counts[item.group] ?? 0) + 1;
  }
  final voices = [
    for (final item in items) Voice(item, several: counts[item.group]! > 1),
  ];
  if (counts.length > 1) {
    for (final voice in voices) {
      voice.checked = false;
    }
  }
  return voices;
}

/// A training result with the user's choices for its import.
class Voice {
  Voice(this.item, {bool several = false})
    : path = item.path,
      inner = item.inner,
      base = item.baseModel,
      scale = item.loraScale,
      state = item.state,
      problem = item.problem,
      name = switch (stageText(item)) {
        final stage when several && stage.isNotEmpty => '${item.name} · $stage',
        _ => item.name,
      },
      checked = item.recommended && item.state == TrainingState.ready;

  final TrainingItem item;
  String path;
  String? inner;
  String name;
  String? base;
  double? scale;
  TrainingState state;
  Problem? problem;
  bool checked;

  /// Whether the user chose the base model.
  bool _choseBase = false;

  /// A chosen base model is being compared with the files.
  bool checking = false;

  /// Why the last action on it failed.
  String? failure;

  bool get ready => state == TrainingState.ready && base != null;

  /// Where the base model is known from.
  String? get evidence => _choseBase
      ? t.training.evidenceUser
      : switch (item.evidence) {
          BaseEvidence.none => null,
          BaseEvidence.config => t.training.evidenceConfig,
          BaseEvidence.record => t.training.evidenceRecord,
          BaseEvidence.tensors => t.training.evidenceTensors,
        };

  /// Stage, kind and base model with its evidence.
  String get summary {
    final stage = stageText(item);
    final base = this.base;
    final evidence = this.evidence;
    return [
      if (stage.isNotEmpty) stage,
      switch (item.kind) {
        'speaker_embedding' => t.training.kindSpeaker,
        'gpt_condition' => t.training.kindCondition,
        _ => t.training.kindVoice,
      },
      if (base != null)
        '${t.training.base} ${baseModelName(base)}'
            '${evidence == null ? '' : ' (${evidence.trim()})'}',
    ].join(' · ');
  }

  void chooseBase(String id) {
    base = id;
    failure = null;
    problem = null;
    _choseBase = true;
    state = TrainingState.ready;
    checked = true;
  }

  /// Continues with the files an export wrote.
  void exported(TrainingItem result) {
    path = result.path;
    inner = result.inner;
    state = result.state;
    problem = result.problem;
    base ??= result.baseModel;
    if (state == TrainingState.needsBase && base != null) {
      state = TrainingState.ready;
    }
    scale ??= result.loraScale;
    failure = null;
    checked = state == TrainingState.ready;
  }

  void imported() {
    state = TrainingState.imported;
    failure = null;
    checked = false;
  }
}
