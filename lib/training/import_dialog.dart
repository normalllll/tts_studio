import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart';
import 'package:tts_studio/training/speaker_dialog.dart';
import 'package:tts_studio/training/voice.dart';

Future<String?> pickTrainingFolder() async =>
    (await FilePicker.pickDirectory(dialogTitle: t.training.chooseProject))
        ?.toFilePath();

/// Files that can hold training results.
const trainingExtensions = ['zip', 'safetensors', 'bin', 'pt', 'pth'];

Future<String?> pickTrainingFile() async => (await FilePicker.pickFile(
  dialogTitle: t.training.chooseFile,
  type: FileType.custom,
  allowedExtensions: trainingExtensions,
))?.path;

/// Asks for a training folder, or a file when [file], and imports the voices
/// the user picks from it. Returns what was imported.
Future<List<AssetEntry>> chooseTraining(
  BuildContext context, {
  bool file = false,
}) async {
  final String? path;
  try {
    path = await (file ? pickTrainingFile() : pickTrainingFolder());
  } catch (error) {
    FrostToast.error(errorText(error));
    return const [];
  }
  if (path == null || !context.mounted) return const [];
  return showTrainingImport(context, path);
}

/// The training results in [path], to pick from.
Future<List<AssetEntry>> showTrainingImport(
  BuildContext context,
  String path,
) async =>
    await showFrostDialog<List<AssetEntry>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TrainingImportDialog(path: path),
    ) ??
    const [];

/// Says how many folders were skipped, and which.
String _skipped(List<String> folders) => [
  t.training.unreadable(n: folders.length),
  ...folders.take(3),
  if (folders.length > 3) '…',
].join('\n');

class TrainingImportDialog extends ConsumerStatefulWidget {
  const TrainingImportDialog({required this.path, super.key});

  final String path;

  @override
  ConsumerState<TrainingImportDialog> createState() =>
      _TrainingImportDialogState();
}

class _TrainingImportDialogState extends ConsumerState<TrainingImportDialog> {
  late var _path = widget.path;
  TrainingScan? _scan;
  Object? _error;
  var _voices = const <Voice>[];
  var _importing = false;
  var _cancelled = false;
  final _imported = <AssetEntry>[];

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    cancelTraining();
    unawaited(closeTraining().catchError((_) {}));
    super.dispose();
  }

  Future<void> _read() async {
    final path = _path;
    setState(() {
      _scan = null;
      _error = null;
      _voices = const [];
    });
    try {
      final scan = await scanTraining(path: path);
      if (!mounted || path != _path) return;
      setState(() {
        _scan = scan;
        _voices = voicesOf(scan.items);
      });
    } catch (error) {
      if (mounted && path == _path) setState(() => _error = error);
    }
  }

  Future<void> _chooseAgain() async {
    try {
      final path = await pickTrainingFolder();
      if (path == null || !mounted) return;
      _path = path;
      await _read();
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  List<Voice> get _chosen => [
    for (final voice in _voices)
      if (voice.checked && voice.ready) voice,
  ];

  /// Imports the ticked voices. A failure stays on its row, and the dialog
  /// closes only when all of them were imported. Those left after a cancel
  /// stay ticked.
  Future<bool> _import() async {
    setState(() => _importing = true);
    _cancelled = false;
    var failed = false;
    for (final voice in _chosen) {
      if (_cancelled) break;
      try {
        final entry = await importTraining(
          request: TrainingImport(
            path: voice.path,
            inner: voice.inner,
            name: voice.name,
            baseModel: voice.base!,
            loraScale: voice.scale,
          ),
        );
        _imported.add(entry);
        voice.imported();
      } catch (error) {
        failed = true;
        voice.failure = _cancelled ? null : errorText(error);
      }
      if (!mounted) return false;
      setState(() {});
    }
    try {
      await ref.read(assetLibraryContentProvider.notifier).reload();
    } catch (error) {
      FrostToast.error(errorText(error));
    }
    if (!mounted) return false;
    setState(() => _importing = false);
    if (failed || _cancelled) return false;
    Navigator.of(context).pop(_imported);
    return false;
  }

  Future<void> _chooseBase(Voice voice, String base) async {
    setState(() => voice.checking = true);
    try {
      await checkTrainingBase(
        path: voice.path,
        inner: voice.inner,
        baseModel: base,
      );
      voice.chooseBase(base);
    } catch (error) {
      voice.failure = errorText(error);
    }
    if (mounted) setState(() => voice.checking = false);
  }

  Future<void> _extract(Voice voice) async {
    final TrainingItem? result;
    try {
      result = await showSpeakerDialog(context, ref, voice);
    } catch (error) {
      FrostToast.error(errorText(error));
      return;
    }
    if (result == null || !mounted) return;
    setState(() => voice.completed(result!));
    FrostToast.success(t.training.extracted);
  }

  Future<void> _adjust(Voice voice) async {
    await showVoiceSettings(context, voice);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scan = _scan;
    final chosen = _chosen.length;
    return FrostDialog(
      title: _title,
      size: FrostDialogSize.wide,
      scrollable: false,
      leadingAction: FrostDialogAction(
        label: t.training.chooseAgain,
        enabled: (scan != null || _error != null) && !_importing,
        onPressed: () async {
          await _chooseAgain();
          return false;
        },
      ),
      actions: [
        FrostDialogAction(
          label: t.common.cancel,
          role: FrostButtonRole.cancel,
          onPressed: () {
            // While running, Cancel stops the import and keeps the choices.
            if (_importing) {
              _cancelled = true;
              cancelTraining();
            } else {
              Navigator.of(context).pop(_imported);
            }
            return false;
          },
        ),
        FrostDialogAction(
          label: t.library.import,
          isDefault: true,
          enabled: chosen > 0 && !_importing,
          onPressed: _import,
        ),
      ],
      content: _content(scan),
    );
  }

  /// Names what was found, and LoRA models until it is known.
  String get _title {
    final kinds = {for (final voice in _voices) voice.item.kind};
    final condition = kinds.remove('gpt_condition');
    final speaker = kinds.remove('speaker_embedding');
    if (kinds.isEmpty && condition) return t.training.titleCondition;
    if (kinds.isEmpty && speaker) return t.training.titleSpeaker;
    return condition ? t.training.titleBoth : t.training.titleVoice;
  }

  Widget _hint(String text) => FrostText(
    text,
    role: FrostTextRole.callout,
    tone: FrostTextTone.secondary,
  );

  Widget _content(TrainingScan? scan) {
    if (_error case final error?) {
      final nothing =
          error is Problem && error.code == ProblemCode.notTrainingResult;
      return FrostEmptyState(
        icon: AppIcons.library,
        title: nothing ? t.training.empty : t.common.failed,
        message: nothing ? t.training.emptyHint : errorText(error),
      );
    }
    if (scan == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FrostActivityIndicator(semanticLabel: t.training.scanning),
            const SizedBox(height: FrostGap.group),
            FrostText(t.training.scanning),
            const SizedBox(height: FrostGap.inline),
            FrostText(
              t.training.scanningHint,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    if (scan.items.isEmpty) {
      return FrostEmptyState(
        icon: AppIcons.library,
        title: t.training.empty,
        message: [
          if (scan.unreadable.isNotEmpty) _skipped(scan.unreadable),
          t.training.emptyHint,
        ].join('\n\n'),
      );
    }
    final groups = <String, List<Voice>>{};
    for (final voice in _voices) {
      groups.putIfAbsent(voice.item.group, () => []).add(voice);
    }
    final sections = groups.values.toList();
    return FrostPanelBleed(
      builder: (context, padding) => ListView.builder(
        primary: true,
        padding: EdgeInsets.only(left: padding.left, right: padding.right),
        itemCount: sections.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Steady(
                  alignment: AlignmentDirectional.topStart,
                  reserve: [
                    _hint(t.training.hint),
                    _hint(t.training.hintSingle),
                  ],
                  child: _hint(
                    _voices.any((voice) => voice.checked)
                        ? t.training.hintSingle
                        : t.training.hint,
                  ),
                ),
                if (_voices.length > 1) ...[
                  const SizedBox(height: FrostGap.related),
                  Row(
                    children: [
                      Expanded(
                        child: FrostWrap(
                          children: [
                            for (final (label, value) in [
                              (t.training.selectAll, true),
                              (t.training.selectNone, false),
                            ])
                              FrostButton.plain(
                                label: label,
                                size: FrostControlSize.compact,
                                onPressed: _importing
                                    ? null
                                    : () => setState(() {
                                        for (final voice in _voices) {
                                          if (voice.ready) {
                                            voice.checked = value;
                                          }
                                        }
                                      }),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: FrostGap.related),
                      FigureText(
                        padCount(
                          t.training.selected(n: _chosen.length),
                          _chosen.length,
                          _voices.length,
                        ),
                      ),
                    ],
                  ),
                ],
                if (scan.unreadable.isNotEmpty) ...[
                  const SizedBox(height: FrostGap.group),
                  FrostInlineBanner(
                    tone: FrostBannerTone.caution,
                    message: _skipped(scan.unreadable),
                  ),
                ],
              ],
            );
          }
          final voices = sections[index - 1];
          return Padding(
            padding: const EdgeInsets.only(top: FrostGap.section),
            child: FrostGroupedSection(
              header: voices.first.item.groupName,
              children: [
                for (final voice in voices)
                  VoiceRow(
                    key: ObjectKey(voice),
                    voice: voice,
                    enabled: !_importing,
                    onChecked: (value) => setState(() => voice.checked = value),
                    onBase: (base) => _chooseBase(voice, base),
                    onAdjust: () => _adjust(voice),
                    onExtract: () => _extract(voice),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One training result: whether to import it, what it is and what it lacks.
class VoiceRow extends StatelessWidget {
  const VoiceRow({
    required this.voice,
    required this.enabled,
    required this.onChecked,
    required this.onBase,
    required this.onAdjust,
    required this.onExtract,
    super.key,
  });

  final Voice voice;
  final bool enabled;
  final ValueChanged<bool> onChecked;
  final ValueChanged<String> onBase;
  final VoidCallback onAdjust;
  final VoidCallback onExtract;

  @override
  Widget build(BuildContext context) {
    final problem = voice.problem;
    final (message, tone) = switch (voice.failure ??
        (problem == null ? null : problemText(problem))) {
      final failure? => (
        failure,
        voice.state == TrainingState.needsSpeaker
            ? FrostTextTone.caution
            : FrostTextTone.negative,
      ),
      _ when voice.state == TrainingState.imported => (
        t.training.stateImported,
        FrostTextTone.positive,
      ),
      _ => (voice.summary, FrostTextTone.secondary),
    };
    final muted = switch (voice.state) {
      TrainingState.imported || TrainingState.unusable => true,
      _ => false,
    };
    return Padding(
      padding: EdgeInsets.all(FrostGap.of(context).rowInset),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FrostCheckbox(
            value: voice.checked && voice.ready,
            semanticLabel: voice.name,
            onChanged: enabled && voice.ready
                ? (value) => onChecked(value == true)
                : null,
          ),
          const SizedBox(width: FrostGap.group),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FrostText(
                  voice.name,
                  role: FrostTextRole.rowTitle,
                  content: true,
                  tone: muted ? FrostTextTone.secondary : FrostTextTone.primary,
                ),
                const SizedBox(height: FrostGap.inline),
                // What happened to it takes the place of what it is.
                Steady(
                  alignment: AlignmentDirectional.topStart,
                  reserve: const [FigureText('\n', maxLines: 2)],
                  child: FrostTooltip(
                    message: message,
                    child: FrostText(
                      message,
                      role: FrostTextRole.footnote,
                      tone: tone,
                      // An unusable file never changes, so its reason and the
                      // next step may take the space they need.
                      maxLines: voice.state == TrainingState.unusable
                          ? null
                          : 2,
                      overflow: voice.state == TrainingState.unusable
                          ? null
                          : TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // Both stay once they were used, so the list keeps its place.
                if (voice.item.state == TrainingState.needsBase) ...[
                  const SizedBox(height: FrostGap.related),
                  Visibility.maintain(
                    visible: voice.base == null,
                    child: FrostText(
                      t.training.baseUnknown,
                      role: FrostTextRole.footnote,
                      tone: FrostTextTone.caution,
                    ),
                  ),
                  const SizedBox(height: FrostGap.inline),
                  BasePicker(
                    value: voice.base,
                    onChanged:
                        enabled &&
                            !voice.checking &&
                            voice.state != TrainingState.imported
                        ? onBase
                        : null,
                  ),
                ],
                if (voice.item.state == TrainingState.needsSpeaker) ...[
                  const SizedBox(height: FrostGap.related),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Builder(
                      builder: (context) {
                        final button = FrostButton.outlined(
                          label: t.training.extract,
                          onPressed: enabled ? onExtract : null,
                        );
                        const done = _Extracted();
                        return voice.state == TrainingState.needsSpeaker
                            ? Steady(reserve: const [done], child: button)
                            : Steady(reserve: [button], child: done);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: FrostGap.related),
          FrostButton.plain(
            label: t.training.adjust,
            onPressed: enabled && voice.ready ? onAdjust : null,
          ),
        ],
      ),
    );
  }
}

/// Takes the place of the button once the speaker embedding is there.
class _Extracted extends StatelessWidget {
  const _Extracted();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      FrostIcon(
        FrostIconSet.of(context).success,
        size: 16,
        color: FrostThemeTokens.of(context).positiveInk,
      ),
      const SizedBox(width: FrostGap.inline),
      Flexible(child: FrostText(t.training.extracted)),
    ],
  );
}

/// The models a voice can have been trained on, by the names users know.
class BasePicker extends StatelessWidget {
  const BasePicker({
    required this.value,
    required this.onChanged,
    this.error,
    super.key,
  });

  final String? value;
  final ValueChanged<String>? onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => FrostPicker<String>.menu(
    label: t.training.baseQuestion,
    value: value ?? '',
    error: error,
    options: [
      if (value == null)
        FrostPickerOption(
          value: '',
          label: t.training.chooseBase,
          enabled: false,
        ),
      for (final base in baseModels())
        FrostPickerOption(value: base.id, label: base.name),
    ],
    onChanged: onChanged,
  );
}

/// Name, base model and strength of one voice, before it is imported.
Future<void> showVoiceSettings(BuildContext context, Voice voice) async {
  final name = TextEditingController(text: voice.name);
  var base = voice.base;
  var scale = voice.scale;
  String? baseError;
  StateSetter? update;
  try {
    await showFrostFormDialog(
      context: context,
      title: t.training.adjustTitle(name: voice.name),
      submitLabel: t.training.done,
      sections: [
        FrostFormSection(
          children: [
            StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                final limit = voice.item.maxLoraScale;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FrostTextField(
                      controller: name,
                      label: t.training.name,
                      autofocus: true,
                    ),
                    const SizedBox(height: FrostGap.group),
                    BasePicker(
                      value: base,
                      error: baseError,
                      onChanged: (value) => setState(() {
                        base = value;
                        baseError = null;
                      }),
                    ),
                    if (base == voice.base && voice.evidence != null) ...[
                      const SizedBox(height: FrostGap.inline),
                      FrostText(
                        voice.evidence!,
                        role: FrostTextRole.footnote,
                        tone: FrostTextTone.secondary,
                      ),
                    ],
                    if (scale != null && limit != null) ...[
                      const SizedBox(height: FrostGap.group),
                      FrostText(
                        '${t.training.strength}  ${scale!.toStringAsFixed(2)}',
                        role: FrostTextRole.callout,
                        tabular: true,
                      ),
                      FrostSlider(
                        value: scale!.clamp(0, limit),
                        max: limit,
                        divisions: (limit / 0.05).round(),
                        semanticLabel: t.training.strength,
                        valueLabel: (value) => value.toStringAsFixed(2),
                        onChanged: (value) => setState(() => scale = value),
                      ),
                      FrostText(
                        t.training.strengthHelp,
                        role: FrostTextRole.footnote,
                        tone: FrostTextTone.secondary,
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ],
      onSubmit: () async {
        if (name.text.trim().isEmpty) return false;
        if (base != voice.base) {
          try {
            await checkTrainingBase(
              path: voice.path,
              inner: voice.inner,
              baseModel: base!,
            );
          } catch (error) {
            update?.call(() => baseError = errorText(error));
            return false;
          }
          voice.chooseBase(base!);
        }
        voice
          ..name = name.text.trim()
          ..scale = scale;
        return true;
      },
    );
  } finally {
    // The closing dialog still builds its fields for a few frames.
    WidgetsBinding.instance.addPostFrameCallback((_) => name.dispose());
  }
}
