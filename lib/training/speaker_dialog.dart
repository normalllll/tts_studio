import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/desktop.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart' show recordingExtensions;
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart';
import 'package:tts_studio/training/entry.dart';

/// Computes the speaker embedding [entry] lacks from the audio it was trained
/// with. Null when the user closes the dialog without a result.
Future<TrainingItem?> showSpeakerDialog(
  BuildContext context,
  WidgetRef ref,
  TrainingEntry entry,
) async {
  // Known before the dialog opens, so nothing in it moves afterwards.
  final (audio, models, inUse) = await (
    trainingAudio(path: entry.path, inner: entry.inner),
    ref.read(modelsProvider.future),
    ref.read(engineModelsProvider.future),
  ).wait;
  if (!context.mounted) return null;
  final installed =
      models.any((model) => _installed(model, entry.base)) ||
      inUse.any((model) => model.baseModel == entry.base);
  final before = ref.read(playbackProvider).path;
  final item = await showFrostDialog<TrainingItem>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _SpeakerDialog(entry: entry, audio: audio, needsModel: !installed),
  );
  // What was played here has no button left to stop it.
  if (context.mounted && ref.read(playbackProvider).path != before) {
    unawaited(ref.read(playbackProvider.notifier).stop());
  }
  return item;
}

bool _installed(ModelEntry model, String? base) =>
    model.baseModel == base && model.phase == ModelPhase.installed;

class _SpeakerDialog extends ConsumerStatefulWidget {
  const _SpeakerDialog({
    required this.entry,
    required this.audio,
    required this.needsModel,
  });

  final TrainingEntry entry;

  /// The clip the training project names.
  final String? audio;

  /// Whether the base model was not installed when the dialog opened. Its
  /// download then stays in the dialog, also once it is done.
  final bool needsModel;

  @override
  ConsumerState<_SpeakerDialog> createState() => _SpeakerDialogState();
}

class _SpeakerDialogState extends ConsumerState<_SpeakerDialog> {
  late var _audio = widget.audio;
  var _running = false;
  String? _error;

  ModelEntry? get _model => ref
      .watch(modelsProvider)
      .value
      ?.where((model) => model.baseModel == widget.entry.base)
      .firstOrNull;

  /// Stops the audio in view before its button shows another or is disabled.
  void _quiet() {
    if (_audio != null && ref.read(playbackProvider).path == _audio) {
      unawaited(ref.read(playbackProvider.notifier).stop());
    }
  }

  Future<void> _choose() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: t.training.audio,
        type: FileType.custom,
        allowedExtensions: recordingExtensions(),
      );
      final path = file?.path;
      if (path == null || !mounted) return;
      _quiet();
      setState(() {
        _audio = path;
        _error = null;
      });
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  Future<void> _extract() async {
    _quiet();
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final result = await computeSpeaker(
        path: widget.entry.path,
        inner: widget.entry.inner,
        audio: _audio!,
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = error is Problem && error.code == ProblemCode.cancelled
            ? null
            : errorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = _model;
    final hasModel = !widget.needsModel || _installed(model!, model.baseModel);
    return FrostDialog(
      title: t.training.extractTitle(name: widget.entry.name),
      actions: [
        FrostDialogAction(
          label: t.common.cancel,
          role: FrostButtonRole.cancel,
          onPressed: () {
            // While running, Cancel stops the work and keeps the choice.
            if (_running) {
              cancelTraining();
            } else {
              Navigator.of(context).pop();
            }
            return false;
          },
        ),
        FrostDialogAction(
          label: t.training.startExtract,
          isDefault: true,
          enabled: _audio != null && hasModel && !_running,
          onPressed: () {
            unawaited(_extract());
            return false;
          },
        ),
      ],
      content: FrostControlScope(
        enabled: !_running,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FrostText(
              widget.audio == null
                  ? t.training.chooseAudio
                  : t.training.confirmAudio,
            ),
            const SizedBox(height: FrostGap.section),
            BesideField(
              field: FrostPathField(
                path: _audio,
                label: t.training.audio,
                placeholder: t.training.notChosen,
                onChoose: _choose,
              ),
              beside: [AudioPreviewButton(path: _audio)],
            ),
            const SizedBox(height: FrostGap.inline),
            FrostText(
              t.training.audioHelp,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
            ),
            if (widget.needsModel) ...[
              const SizedBox(height: FrostGap.section),
              FrostText(
                t.training.needsBase(name: baseModelName(widget.entry.base!)),
              ),
              const SizedBox(height: FrostGap.related),
              FrostGroupedSection(children: [ModelTile(model: model!)]),
            ],
            const SizedBox(height: FrostGap.group),
            // Progress and failure in one place at the end of the form.
            Steady(
              alignment: AlignmentDirectional.topStart,
              reserve: const [FigureText('\n', maxLines: 2)],
              child: _running
                  ? Row(
                      children: [
                        FrostActivityIndicator(
                          semanticLabel: t.training.extracting,
                        ),
                        const SizedBox(width: FrostGap.group),
                        Expanded(child: FigureText(t.training.extracting)),
                      ],
                    )
                  : switch (_error) {
                      final error? => FrostTooltip(
                        message: error,
                        child: FigureText(
                          error,
                          tone: FrostTextTone.negative,
                          maxLines: 2,
                        ),
                      ),
                      null => null,
                    },
            ),
          ],
        ),
      ),
    );
  }
}
