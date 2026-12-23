import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/tone.dart';
import 'package:tts_studio/src/rust/api/engines.dart';

typedef EngineStatusView = ({Tone tone, String label, bool pulse});

EngineStatusView engineStatus(EngineSnapshot? snapshot) {
  return switch (snapshot?.phase) {
    null || EnginePhase.stopped => (
      tone: Tone.neutral,
      label: t.engines.notStarted,
      pulse: false,
    ),
    EnginePhase.starting => (
      tone: Tone.warning,
      label: t.engines.starting,
      pulse: true,
    ),
    EnginePhase.ready when snapshot!.busy => (
      tone: Tone.accent,
      label: t.engines.generating,
      pulse: true,
    ),
    EnginePhase.ready => (
      tone: Tone.success,
      label: t.engines.ready,
      pulse: false,
    ),
    EnginePhase.stopping => (
      tone: Tone.warning,
      label: t.engines.stopping,
      pulse: true,
    ),
    EnginePhase.failed => (
      tone: Tone.danger,
      label: t.common.failed,
      pulse: false,
    ),
  };
}

/// A precision as the engine settings name it.
String precisionName(String id) => switch (id) {
  'f32' => 'FP32',
  'f16' => 'FP16',
  _ => id.toUpperCase(),
};

bool isRunning(EngineSnapshot? snapshot) => switch (snapshot?.phase) {
  EnginePhase.starting || EnginePhase.ready || EnginePhase.stopping => true,
  _ => false,
};
