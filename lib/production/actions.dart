import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/voices.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/synthesis/styles.dart';

/// Runs [action] and reports a failure as a notice.
Future<void> attempt(FutureOr<void> Function() action) async {
  try {
    await action();
  } catch (error) {
    FrostToast.error(errorText(error));
  }
}

/// Asks what to do with edits that are not applied yet. False keeps the user
/// on the segment.
Future<bool> settleEdits(BuildContext context, Dubbing dubbing) async {
  final draft = dubbing.draft;
  if (draft == null || !draft.dirty) return true;
  final apply = await showFrostAlert<bool>(
    context: context,
    title: t.production.leaveTitle(n: dubbing.activeIndex + 1),
    message: t.production.leaveMessage,
    actions: [
      FrostDialogAction(
        label: t.production.keepEditing,
        role: FrostButtonRole.cancel,
      ),
      FrostDialogAction(label: t.production.discardEdits, value: false),
      FrostDialogAction(
        label: t.production.apply,
        value: true,
        isDefault: true,
      ),
    ],
  );
  if (apply == null) return false;
  if (!apply) {
    draft.reset();
    return true;
  }
  try {
    dubbing.applyDraft();
    return true;
  } catch (error) {
    FrostToast.error(errorText(error));
    return false;
  }
}

/// Shows segment [index], settling edits to the one before first.
Future<bool> openSegment(
  BuildContext context,
  Dubbing dubbing,
  int index, {
  bool open = false,
}) async {
  if (index != dubbing.activeIndex && !await settleEdits(context, dubbing)) {
    return false;
  }
  dubbing.select(index, open: open);
  return true;
}

/// Generates [jobs]. Another engine may have to stop first, which is asked.
Future<void> generateLines(
  BuildContext context,
  Dubbing dubbing,
  List<Line> jobs, {
  Json? assisted,
  bool independent = false,
}) async {
  if (dubbing.busy) return;
  // A batch goes on after the view it was started from is gone.
  final host = Navigator.of(context, rootNavigator: true).context;
  if (!await settleEdits(context, dubbing)) return;
  await attempt(
    () => dubbing.generate(
      jobs,
      assisted: assisted,
      independent: independent,
      allowStart: (engine) async =>
          host.mounted && await confirmEngineStart(host, engine),
    ),
  );
}

/// Gives [lines] another voice. Where that means another engine for finished
/// recordings, the consequences come first; every change can be undone.
Future<void> changeVoice(
  BuildContext context,
  WidgetRef ref,
  Dubbing dubbing,
  List<Line> lines,
  VoiceChoice voice,
) async {
  final l = t.production;
  final library = ref.read(voiceLibraryProvider);
  final problem = voice.problem(library.forms[voice.engine]);
  if (problem != null) {
    FrostToast.error(problem);
    return;
  }
  final effect = dubbing.voiceEffect(lines, voice);
  if (effect.locked == lines.length) {
    FrostToast.warning(l.allLocked);
    return;
  }
  if (!await settleEdits(context, dubbing) || !context.mounted) return;
  final notes = [
    if (effect.redo > 0) l.changeRedo(n: effect.redo),
    if (effect.locked > 0) l.changeLocked(n: effect.locked),
  ];
  final otherEngine = lines.any(
    (line) => !line.locked && line.engine != voice.engine,
  );
  if (otherEngine && effect.redo > 0) {
    final confirmed = await showFrostConfirm(
      context: context,
      title: l.changeVoiceTitle(name: voice.label),
      message: [
        l.changeEngine(
          name: voice.label,
          engine: library.engineName(voice.engine),
        ),
        ...notes,
      ].join('\n'),
      confirmLabel: l.changeConfirm,
      destructive: false,
    );
    if (!confirmed) return;
  }
  await attempt(() {
    dubbing.assign(lines, voice);
    FrostToast.success(
      l.voiceChanged(name: voice.label),
      description: notes.isEmpty ? null : notes.join('\n'),
      actionLabel: t.common.undo,
      onAction: () => attempt(dubbing.undo),
    );
  });
}

/// Saves the voice of [line], with its timing, as a preset.
Future<void> saveVoice(WidgetRef ref, Line line) => openStyle(
  ref,
  line.engine,
  Preset(
    name: '',
    params: {
      ...line.params,
      '_role': line.role,
      '_mix': {...line.effects}..remove('target'),
      if (line.take != null) '_preview': line.take!.path,
    },
  ),
  create: true,
);

/// Plays or pauses what the segment's play button is set to.
Future<void> playSegment(
  WidgetRef ref,
  Dubbing dubbing,
  int index, [
  ListenMode? mode,
]) => attempt(() async {
  final path = await dubbing.clip(index, mode);
  if (path != null) await ref.read(playbackProvider.notifier).toggle(path);
});

/// Asks for a text file and returns what it says.
Future<String?> importText() async {
  final path = (await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['txt'],
  ))?.path;
  if (path == null) return null;
  final String text;
  try {
    text = utf8.decode(await File(path).readAsBytes());
  } on FormatException {
    throw UserMessage(t.production.notUtf8);
  }
  if (text.trim().isEmpty) throw UserMessage(t.synthesis.enterText);
  return text;
}

/// Asks for a project file and opens it.
Future<void> openProject(BuildContext context, Dubbing dubbing) async {
  if (dubbing.busy || !await settleEdits(context, dubbing)) return;
  await attempt(() async {
    final path = (await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
      dialogTitle: t.production.open,
    ))?.path;
    if (path != null) await dubbing.open(Script.open(File(path)));
  });
}

/// Opens the project from last time, or with [previous] the one before the
/// project that is open.
Future<void> openLast(
  BuildContext context,
  Dubbing dubbing, {
  bool previous = false,
}) async {
  if (dubbing.busy || !await settleEdits(context, dubbing)) return;
  await attempt(() async {
    final script = await dubbing.last(previous: previous);
    if (script == null) {
      FrostToast.warning(t.frost.noItems);
    } else {
      await dubbing.open(script);
    }
  });
}
