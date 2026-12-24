import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:frost_ui/desktop.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart';
import 'package:tts_studio/training/voice.dart';

/// Exports [voice] with a Python environment of the training project. Null
/// when the user closes the dialog without a result.
Future<TrainingItem?> showTrainingExport(
  BuildContext context, {
  required Voice voice,
  required String root,
  required List<String> pythons,
}) => showFrostDialog<TrainingItem>(
  context: context,
  barrierDismissible: false,
  builder: (_) =>
      TrainingExportDialog(voice: voice, root: root, pythons: pythons),
);

class TrainingExportDialog extends StatefulWidget {
  const TrainingExportDialog({
    required this.voice,
    required this.root,
    required this.pythons,
    super.key,
  });

  final Voice voice;
  final String root;
  final List<String> pythons;

  @override
  State<TrainingExportDialog> createState() => _TrainingExportDialogState();
}

class _TrainingExportDialogState extends State<TrainingExportDialog> {
  late final _pythons = [...widget.pythons];
  late String? _python = _pythons.firstOrNull;

  /// Versions of the environment once it passed the check.
  String? _version;
  String? _pythonError;
  var _checking = false;
  String? _baseFolder;
  String? _audio;
  var _exporting = false;
  String? _error;

  ExportNeed get _need => widget.voice.item.exportNeed ?? ExportNeed.adapter;
  bool get _speaker => _need == ExportNeed.speakerEmbedding;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
    if (_speaker) unawaited(_findMaterials());
  }

  Future<void> _findMaterials() async {
    try {
      final found = await exportMaterials(
        path: widget.voice.path,
        inner: widget.voice.inner,
      );
      if (!mounted) return;
      setState(() {
        _baseFolder ??= found.baseFolder;
        _audio ??= found.audio;
      });
    } catch (_) {
      // The user chooses both; nothing could be prefilled.
    }
  }

  Future<void> _check() async {
    final python = _python;
    if (python == null) return;
    setState(() {
      _checking = true;
      _version = null;
      _pythonError = null;
    });
    String? version, failure;
    try {
      version = await checkPython(python: python, need: _need);
    } catch (error) {
      failure = errorText(error);
    }
    if (!mounted || python != _python) return;
    setState(() {
      _checking = false;
      _version = version;
      _pythonError = failure;
    });
  }

  Future<void> _pick(
    Future<String?> Function() pick,
    ValueSetter<String> set,
  ) async {
    try {
      final path = await pick();
      if (path != null && mounted) setState(() => set(path));
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  Future<void> _choosePython() async {
    await _pick(
      () async => (await FilePicker.pickFile(
        dialogTitle: t.training.choosePython,
        type: FileType.custom,
        allowedExtensions: const ['exe'],
      ))?.path,
      (path) {
        if (!_pythons.contains(path)) _pythons.add(path);
        _python = path;
      },
    );
    await _check();
  }

  bool get _ready =>
      _version != null &&
      !_checking &&
      (!_speaker || (_baseFolder != null && _audio != null));

  Future<bool> _export() async {
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final result = await exportTraining(
        request: TrainingExport(
          path: widget.voice.path,
          inner: widget.voice.inner,
          python: _python!,
          materials: ExportMaterials(baseFolder: _baseFolder, audio: _audio),
        ),
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        _exporting = false;
        _error = error is Problem && error.code == ProblemCode.cancelled
            ? null
            : errorText(error);
      });
    }
    return false;
  }

  String _label(String python) => p.isWithin(widget.root, python)
      ? p.relative(python, from: widget.root)
      : python;

  @override
  Widget build(BuildContext context) => FrostDialog(
    title: t.training.exportTitle(name: widget.voice.name),
    actions: [
      FrostDialogAction(
        label: t.common.cancel,
        role: FrostButtonRole.cancel,
        onPressed: () {
          // While running, Cancel stops the export and keeps the choices.
          if (_exporting) {
            cancelTraining();
          } else {
            Navigator.of(context).pop();
          }
          return false;
        },
      ),
      FrostDialogAction(
        label: t.training.startExport,
        isDefault: true,
        enabled: _ready && !_exporting,
        onPressed: () {
          unawaited(_export());
          return false;
        },
      ),
    ],
    content: FrostControlScope(enabled: !_exporting, child: _form()),
  );

  Widget _progress() => Row(
    children: [
      FrostActivityIndicator(semanticLabel: t.training.exporting),
      const SizedBox(width: FrostGap.group),
      Expanded(child: FigureText(t.training.exporting)),
    ],
  );

  Widget _form() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FrostText(_speaker ? t.training.exportSpeaker : t.training.exportAdapter),
      const SizedBox(height: FrostGap.related),
      FrostText(
        t.training.exportPromise,
        role: FrostTextRole.footnote,
        tone: FrostTextTone.secondary,
      ),
      const SizedBox(height: FrostGap.section),
      if (_pythons.isEmpty)
        FrostText(t.training.pythonNone, tone: FrostTextTone.caution)
      else
        FrostPicker<String>.menu(
          label: t.training.python,
          value: _python,
          options: [
            for (final python in _pythons)
              FrostPickerOption(value: python, label: _label(python)),
          ],
          onChanged: (value) {
            _python = value;
            unawaited(_check());
          },
        ),
      const SizedBox(height: FrostGap.inline),
      Row(
        children: [
          Expanded(
            child: FrostTooltip(
              message: _pythonError ?? '',
              child: FigureText(
                _checking
                    ? t.training.pythonChecking
                    : _pythonError ?? _version ?? ' ',
                tone: _checking
                    ? FrostTextTone.secondary
                    : _pythonError != null
                    ? FrostTextTone.negative
                    : FrostTextTone.positive,
              ),
            ),
          ),
          FrostButton.plain(
            label: t.training.choosePython,
            onPressed: _choosePython,
          ),
        ],
      ),
      if (_speaker) ...[
        const SizedBox(height: FrostGap.group),
        FrostPathField(
          path: _baseFolder,
          label: t.training.baseFolder,
          help: t.training.baseFolderHelp,
          placeholder: t.training.notChosen,
          onChoose: () => _pick(
            () async => (await FilePicker.pickDirectory(
              dialogTitle: t.training.baseFolder,
            ))?.toFilePath(),
            (path) => _baseFolder = path,
          ),
        ),
        const SizedBox(height: FrostGap.group),
        FrostPathField(
          path: _audio,
          label: t.training.audio,
          help: t.training.audioHelp,
          placeholder: t.training.notChosen,
          onChoose: () => _pick(
            () async => (await FilePicker.pickFile(
              dialogTitle: t.training.audio,
              type: FileType.custom,
              allowedExtensions: const ['wav', 'mp3', 'flac', 'm4a', 'ogg'],
            ))?.path,
            (path) => _audio = path,
          ),
        ),
      ],
      const SizedBox(height: FrostGap.group),
      // Progress and failure in one place at the end of the form.
      Steady(
        reserve: const [FigureText('\n', maxLines: 2)],
        child: _exporting
            ? _progress()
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
  );
}
