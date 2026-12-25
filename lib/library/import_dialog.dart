import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/library/range.dart';
import 'package:tts_studio/params/param_form.dart' show AudioPreviewButton;
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/assets.dart';

/// Seconds of speech that imitate a speaker well; longer recordings slow the
/// engines down or are cut by them.
const _shortest = 3.0;
const _longest = 15.0;

/// The path of an audio file the user picks, or null.
Future<String?> pickRecording() async => (await FilePicker.pickFile(
  dialogTitle: t.library.importTitle,
  type: FileType.custom,
  allowedExtensions: recordingExtensions(),
))?.path;

/// Asks for a recording and its details, then imports it. Null when
/// cancelled.
Future<AssetEntry?> chooseReference(BuildContext context, WidgetRef ref) async {
  final String? path;
  try {
    path = await pickRecording();
  } catch (error) {
    FrostToast.error(errorText(error));
    return null;
  }
  if (path == null || !context.mounted) return null;
  return showReferenceImport(context, ref, path);
}

/// The details of the recording at [path].
Future<AssetEntry?> showReferenceImport(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  // Read first: what is known of the recording decides the fields.
  final draft = _Draft(path);
  await draft.read();
  if (!context.mounted) {
    draft.dispose();
    return null;
  }
  final dialog = FrostFormDialogController();
  final library = ref.read(assetLibraryContentProvider.notifier);
  final player = ref.read(playbackProvider.notifier);
  AssetEntry? imported;
  try {
    await showFrostFormDialog(
      context: context,
      title: t.library.importTitle,
      submitLabel: t.library.import,
      controller: dialog,
      sections: [
        FrostFormSection(children: [_Fields(draft: draft)]),
      ],
      onSubmit: () async {
        dialog.errorSummary = null;
        if (!draft.usable) return false;
        try {
          final name = draft.name.text.trim();
          if (name.isEmpty) throw UserMessage(t.library.nameRequired);
          final range = draft.range?.required;
          // The player keeps its file open while it plays.
          await player.stop();
          imported = await library.importReference(
            source: draft.path,
            name: name,
            text: draft.text.text,
            language: draft.language,
            start: range?.start,
            end: range?.end,
          );
          return true;
        } catch (error) {
          dialog.errorSummary = errorText(error);
          return false;
        }
      },
    );
    unawaited(player.stop());
    return imported;
  } finally {
    // The closing dialog still builds its fields for a few frames.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      draft.dispose();
      dialog.dispose();
    });
  }
}

class _Draft {
  _Draft(this.path)
    : name = TextEditingController(text: p.basenameWithoutExtension(path));

  String path;
  final TextEditingController name;
  final text = TextEditingController();
  String language = '';

  /// Seconds, null when the recording could not be read, which [error] then
  /// explains.
  double? length;
  String? error;

  bool get usable => length != null;

  /// The part to use of a recording that is too long.
  RangeDraft? range;

  Future<void> read() async {
    double? length;
    String? error;
    try {
      length = await recordingDuration(path: path);
    } catch (e) {
      error = errorText(e);
    }
    this.length = length;
    this.error = error;
    range?.dispose();
    range = length != null && length > _longest
        ? RangeDraft(length, end: _longest)
        : null;
  }

  void dispose() {
    name.dispose();
    text.dispose();
    range?.dispose();
  }
}

class _Fields extends StatefulWidget {
  const _Fields({required this.draft});

  final _Draft draft;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  Future<void> _chooseAnother() async {
    try {
      final path = await pickRecording();
      if (path == null || !mounted) return;
      final draft = widget.draft
        ..path = path
        ..name.text = p.basenameWithoutExtension(path);
      await draft.read();
      if (mounted) setState(() {});
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  Widget _recording() {
    final length = widget.draft.length;
    if (length == null) {
      return FrostInlineBanner(
        tone: FrostBannerTone.negative,
        message: widget.draft.error ?? t.problem.audioUnreadable,
        actionLabel: t.library.chooseAnother,
        onAction: _chooseAnother,
      );
    }
    final seconds = length.toStringAsFixed(1);
    final range = widget.draft.range;
    if (range != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostInlineBanner(
            tone: FrostBannerTone.caution,
            message: t.library.recordingLong(
              seconds: seconds,
              kept: _longest.round(),
            ),
          ),
          const SizedBox(height: FrostGap.group),
          RangeFields(path: widget.draft.path, draft: range),
        ],
      );
    }
    final short = length < _shortest;
    return Row(
      children: [
        AudioPreviewButton(path: widget.draft.path),
        const SizedBox(width: FrostGap.related),
        Expanded(
          child: FrostText(
            short
                ? t.library.recordingShort(seconds: seconds)
                : t.library.recordingLength(seconds: seconds),
            tone: short ? FrostTextTone.caution : FrostTextTone.secondary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _recording(),
        const SizedBox(height: FrostGap.group),
        FrostTextField(
          controller: draft.text,
          label: t.library.referenceText,
          help: t.library.referenceTextHelp,
          minLines: 4,
          maxLines: 4,
          autofocus: true,
        ),
        const SizedBox(height: FrostGap.group),
        FrostTextField(controller: draft.name, label: t.library.name),
        const SizedBox(height: FrostGap.group),
        FrostPicker<String>.menu(
          label: t.library.language,
          value: draft.language,
          options: [
            for (final MapEntry(:key, :value) in assetLanguages.entries)
              FrostPickerOption(value: key, label: value),
          ],
          onChanged: (value) => setState(() => draft.language = value),
        ),
      ],
    );
  }
}
