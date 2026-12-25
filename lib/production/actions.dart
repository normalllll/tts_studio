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
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/models.dart' show ModelEntry;
import 'package:tts_studio/src/rust/api/quality.dart' as quality;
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

/// Shows the results of checking the recordings. Where there is something to
/// check, the first time offers the model that also checks the words.
Future<void> showReview(BuildContext context, Dubbing dubbing) async {
  dubbing.show(DubbingView.review);
  if (dubbing.lines.every((line) => line.take == null)) {
    return _findModel(dubbing);
  }
  // An existing report stays unless its user asks for a check.
  final report = dubbing.inspection.rows.any((row) => row['checked'] != false);
  await _offerModel(context, dubbing, otherwise: !report);
}

/// Checks the project's recordings, or the WAV files in [folder].
Future<void> checkRecordings(
  BuildContext context,
  Dubbing dubbing, {
  String? folder,
}) async {
  if (!await _offerModel(context, dubbing, folder: folder)) {
    await dubbing.inspection.check(folder: folder);
  }
}

/// Notices a speech model whose files the user put in place by hand.
Future<void> _findModel(Dubbing dubbing) async {
  try {
    await dubbing.ref.read(speechModelProvider.notifier).reload();
  } catch (error) {
    logFailure('$error');
  }
}

/// Offers the missing model once. Whether that settled the check: it goes on
/// when the model is installed, or did the basic part unless [otherwise] is
/// false.
Future<bool> _offerModel(
  BuildContext context,
  Dubbing dubbing, {
  String? folder,
  bool otherwise = true,
}) async {
  // The view it was asked from may be gone by the time the size is known.
  final host = Navigator.of(context, rootNavigator: true).context;
  final inspection = dubbing.inspection;
  final models = dubbing.ref.read(speechModelProvider.notifier);
  await _findModel(dubbing);
  if (inspection.speech || inspection.running || await models.asked()) {
    return false;
  }
  final ModelEntry model;
  final BigInt lacking;
  try {
    model = await dubbing.ref.read(speechModelProvider.future);
    lacking = await quality.speechModelShortfall();
  } catch (error) {
    logFailure('$error');
    return false;
  }
  if (inspection.speech || !host.mounted) return false;
  final l = t.production;
  final enough = lacking == BigInt.zero;
  final download = await showFrostDialog<bool>(
    context: host,
    builder: (context) => FrostDialog(
      title: l.qcPromptTitle,
      actions: [
        FrostDialogAction(
          label: l.qcPromptLater,
          value: false,
          role: FrostButtonRole.cancel,
          isDefault: !enough,
        ),
        FrostDialogAction(
          label: l.qcPromptDownload,
          value: true,
          enabled: enough,
          isDefault: enough,
        ),
      ],
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FrostText(l.qcPrompt),
          const SizedBox(height: FrostGap.group),
          FrostText(t.models.speechName, weight: FrostTextWeight.semibold),
          Note(
            l.qcPromptSize(
              download: sizeText(model.downloadBytes),
              disk: sizeText(model.diskBytes),
            ),
          ),
          if (!enough)
            Note(
              l.qcPromptShort(size: sizeText(lacking)),
              tone: FrostTextTone.negative,
            ),
          const SizedBox(height: FrostGap.group),
          Note(l.qcPromptNote),
        ],
      ),
    ),
  );
  await models.remember();
  if (download ?? false) {
    await attempt(() => inspection.installThenCheck(folder: folder));
  } else if (otherwise) {
    await inspection.check(folder: folder);
  }
  return true;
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
  // A segment the batch leaves alone can go on being edited.
  final active = dubbing.active;
  if (active != null &&
      dubbing.needs(jobs, active) &&
      !await settleEdits(context, dubbing)) {
    return;
  }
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

/// Gives [lines] another LoRA or reference audio. Where that means another
/// engine for finished recordings, the consequences come first; every change can
/// be undone.
Future<void> changeChoice(
  BuildContext context,
  WidgetRef ref,
  Dubbing dubbing,
  List<Line> lines,
  SpeechChoice choice,
) async {
  final l = t.production;
  final library = ref.read(choiceLibraryProvider);
  final problem = choice.problem(library.forms[choice.engine]);
  if (problem != null) {
    FrostToast.error(problem);
    return;
  }
  final effect = dubbing.choiceEffect(lines, choice);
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
    (line) => !line.locked && line.engine != choice.engine,
  );
  if (otherEngine && effect.redo > 0) {
    final confirmed = await showFrostConfirm(
      context: context,
      title: l.changeChoiceTitle(name: choice.label),
      message: [
        l.changeEngine(
          name: choice.label,
          engine: library.engineName(choice.engine),
        ),
        ...notes,
      ].join('\n'),
      confirmLabel: l.changeConfirm,
      destructive: false,
    );
    if (!confirmed) return;
  }
  await attempt(() {
    dubbing.assign(lines, choice);
    FrostToast.success(
      l.choiceChanged(name: choice.label),
      description: notes.isEmpty ? null : notes.join('\n'),
      actionLabel: t.common.undo,
      onAction: () => attempt(dubbing.undo),
    );
  });
}

/// Saves the settings of [line], with its timing, as a preset.
Future<void> saveChoice(WidgetRef ref, Line line) => openStyle(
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
