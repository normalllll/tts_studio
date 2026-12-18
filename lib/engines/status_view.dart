import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/shared/tone.dart';

/// Frost tones for an engine, gateway or injector state. Transitions (starting,
/// stopping, generating) take the accent.
FrostStatusTone statusTone(Tone tone) => switch (tone) {
  Tone.neutral => FrostStatusTone.neutral,
  Tone.accent || Tone.warning => FrostStatusTone.accent,
  Tone.success => FrostStatusTone.positive,
  Tone.danger => FrostStatusTone.negative,
};

FrostBadgeTone badgeTone(Tone tone) => switch (tone) {
  Tone.neutral => FrostBadgeTone.neutral,
  Tone.accent || Tone.warning => FrostBadgeTone.accent,
  Tone.success => FrostBadgeTone.positive,
  Tone.danger => FrostBadgeTone.negative,
};
