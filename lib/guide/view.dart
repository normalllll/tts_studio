import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/loading.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/problem.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/drop.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/page.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/params/param_form.dart' show AudioPreviewButton;
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart' show baseModels;
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/training/import_dialog.dart';
import 'package:tts_studio/training/voice.dart' show baseModelName;
import 'package:tts_studio/ui/custom/setup_steps.dart';

/// The way to the first spoken sentence, in three steps: a base model, a LoRA
/// model or reference audio, and listening. A step is done when what it needs is on the disk; it then
/// folds to one line and the next one opens.
class GuideView extends ConsumerStatefulWidget {
  const GuideView({super.key});

  @override
  ConsumerState<GuideView> createState() => _GuideViewState();
}

class _GuideViewState extends ConsumerState<GuideView> {
  final _scroll = ScrollController();
  final _keys = [GlobalKey(), GlobalKey(), GlobalKey()];

  /// The step the user went back to; null follows the progress.
  int? _opened;
  var _heard = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(int? step) => setState(() => _opened = step);

  /// Brings [step] to the top once it is laid out.
  void _show(int step) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    if (step == 0) {
      _scroll.jumpTo(0);
    } else {
      _showEnd(step);
    }
  });

  /// Brings the end of [step], which holds its next button, into view.
  void _showEnd(int step) {
    final target = _keys[step].currentContext;
    if (target == null || !target.mounted) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 200),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  static int _current(GuideProgress progress) => progress.model == null
      ? 0
      : progress.voiceDone
      ? 2
      : 1;

  void _imported(AssetEntry recording) {
    final guide = ref.read(guideProvider.notifier);
    final progress = ref.read(guideProgressProvider);
    if (progress.zeroShot && !progress.needsReference) {
      guide.choosePurpose(GuidePurpose.recording);
    }
    guide.chooseReference(recording.id);
  }

  @override
  Widget build(BuildContext context) {
    final guide = ref.watch(guideProvider);
    final progress = ref.watch(guideProgressProvider);
    final tutorial = tutorialFrom(ref.watch(tutorialsProvider));
    ref.listen(guideProgressProvider, (before, after) {
      // Finishing a step moves on, also from one the user had opened.
      if (before == null || _current(before) == _current(after)) return;
      _open(null);
      _show(_current(after));
    });
    ref.listen(guideProvider.select((guide) => guide.base), (_, base) {
      if (base == null || ref.read(guideProgressProvider).model != null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showEnd(0);
      });
    });
    final next = _current(progress);
    final skip = ref.read(guideProvider.notifier).close;
    final current = _opened ?? next;
    final voice = progress.voice?.name, recording = progress.reference?.name;
    final steps = [
      (
        t.guide.stepModel,
        progress.model != null,
        guide.base == null
            ? null
            : t.guide.stepDone(
                step: t.guide.stepModel,
                value: baseModelName(guide.base!),
              ),
      ),
      (
        t.guide.stepVoice,
        progress.voiceDone,
        voice == null
            ? t.guide.stepDone(step: t.guide.reference, value: recording ?? '')
            : t.guide.stepDone(
                step: assetKindName(progress.voice!),
                value: progress.needsReference
                    ? t.guide.voiceAndRecording(
                        voice: voice,
                        recording: recording ?? '',
                      )
                    : voice,
              ),
      ),
      (t.guide.stepListen, _heard, null),
    ];
    return RecordingDrop(
      destination: Destination.synthesis,
      onImported: _imported,
      child: FrostPinnedChrome(
        chrome: FrostPageHeader(
          title: FrostText(t.guide.title),
          actions: [
            if (tutorial != null)
              FrostToolbarItem.action(
                icon: FrostIconSet.of(context).externalLink,
                label: tutorial.chineseOnly
                    ? t.guide.tutorialChinese
                    : t.guide.tutorial,
                showsLabel: true,
                onPressed: () => openInBrowser(tutorial.url),
              ),
            FrostToolbarItem.custom(
              builder: (_) =>
                  FrostButton.outlined(label: t.guide.skip, onPressed: skip),
              minWidth: MediaQuery.textScalerOf(context).scale(100),
              priority: FrostToolbarPriority.high,
              plated: true,
              overflowEntry: FrostMenuAction(t.guide.skip, onSelected: skip),
            ),
          ],
        ),
        body: CustomScrollView(
          controller: _scroll,
          slivers: [
            const FrostChromeSpacer(),
            FrostSliverContentColumn(
              maxWidth: FrostMetrics.readingMaxWidth,
              sliver: SliverPadding(
                padding: const EdgeInsets.only(bottom: FrostGap.section),
                // Kept whole: a lazy list would drop the running last step when
                // it scrolls out of view.
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SetupSteps(
                        steps: [for (final step in steps) (step.$1, step.$2)],
                        current: current,
                        onSelected: (index) => index > next
                            ? null
                            : () {
                                _open(index);
                                _show(index);
                              },
                      ),
                      for (final (index, (label, done, summary))
                          in steps.indexed) ...[
                        const SizedBox(height: FrostGap.group),
                        KeyedSubtree(
                          key: _keys[index],
                          child: _Step(
                            title: '${index + 1}. $label',
                            summary: done ? summary : null,
                            open: index == current,
                            onOpen: index > next ? null : () => _open(index),
                            // The last step keeps its result while folded.
                            child: switch (index) {
                              0 => _ModelStep(
                                guide: guide,
                                progress: progress,
                                onNext: done ? () => _open(null) : null,
                              ),
                              1 => _SpeakerStep(
                                guide: guide,
                                progress: progress,
                                onNext: done ? () => _open(null) : null,
                              ),
                              _ => _ListenStep(
                                guide: guide,
                                progress: progress,
                                onHeard: (heard) =>
                                    setState(() => _heard = heard),
                              ),
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One step: its content while it is open, otherwise a line that says what was
/// chosen, with a button to change it.
class _Step extends StatelessWidget {
  const _Step({
    required this.title,
    required this.summary,
    required this.open,
    required this.onOpen,
    required this.child,
  });

  final String title;

  /// What a finished step came to; null while it is not finished.
  final String? summary;
  final bool open;

  /// Null while an earlier step is missing.
  final VoidCallback? onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!open)
        FrostSurface(
          role: FrostSurfaceRole.module,
          edge: FrostSurfaceEdge.none,
          elevated: false,
          borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FrostGap.panelInset,
              vertical: FrostGap.related,
            ),
            child: Row(
              children: [
                if (summary != null) ...[
                  FrostIcon(
                    FrostIconSet.of(context).check,
                    size: FrostControlSize.small.iconSize,
                    color: FrostThemeTokens.of(context).positiveInk,
                  ),
                  const SizedBox(width: FrostGap.related),
                ],
                Expanded(
                  child: FrostText(
                    summary ?? title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    tone: summary == null
                        ? FrostTextTone.secondary
                        : FrostTextTone.primary,
                  ),
                ),
                if (summary != null)
                  FrostButton.plain(
                    label: t.guide.change,
                    size: FrostControlSize.compact,
                    onPressed: onOpen,
                  ),
              ],
            ),
          ),
        ),
      Visibility(
        visible: open,
        maintainState: true,
        child: SectionCard(title: title, child: child),
      ),
    ],
  );
}

/// The button that leaves a finished step the user has opened again.
class _Next extends StatelessWidget {
  const _Next({required this.onNext});

  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => onNext == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: FrostGap.group),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FrostButton.prominent(
              label: t.guide.next,
              onPressed: onNext,
            ),
          ),
        );
}

/// Lets the user pick LoRA models and continues with the first of them.
Future<void> _importVoice(
  BuildContext context,
  WidgetRef ref, {
  bool file = false,
}) async {
  final imported = await chooseTraining(context, file: file);
  if (imported.isNotEmpty && context.mounted) {
    ref.read(guideProvider.notifier).chooseVoice(imported.first);
  }
}

class _ModelStep extends ConsumerWidget {
  const _ModelStep({
    required this.guide,
    required this.progress,
    required this.onNext,
  });

  final GuideState guide;
  final GuideProgress progress;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(guideProvider.notifier);
    final models = ref.watch(modelsProvider).value ?? const <ModelEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostPicker<String>.cards(
          label: t.guide.stepModel,
          value: guide.base,
          options: [
            for (final base in baseModels())
              FrostPickerOption(
                value: base.id,
                label: base.name,
                subtitle: _facts(base.id, models),
              ),
          ],
          onChanged: controller.chooseBase,
        ),
        if (guide.base == null) ...[
          const SizedBox(height: FrostGap.group),
          FrostText(
            t.guide.modelUnknown,
            role: FrostTextRole.footnote,
            tone: FrostTextTone.secondary,
          ),
          const SizedBox(height: FrostGap.related),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FrostButton.outlined(
              label: t.guide.identify,
              onPressed: () => _importVoice(context, ref),
            ),
          ),
        ],
        if (guide.base case final base?) ...[
          const SizedBox(height: FrostGap.group),
          _Install(base: base, model: progress.model),
        ],
        _Next(onNext: onNext),
      ],
    );
  }
}

/// What sets a base model apart from the others.
String _facts(String base, List<ModelEntry> models) {
  final languages =
      models.where((m) => m.baseModel == base).firstOrNull?.languages ??
      const <String>[];
  return [
    if (base == 'qwen3-tts-12hz-1.7b-base') t.guide.recommended,
    if (base == 'qwen3-tts-12hz-0.6b-base') t.guide.lighter,
    if (languages.length > 3)
      t.guide.languages(n: languages.length)
    else if (languages.isNotEmpty)
      languages
          .map((code) => assetLanguages[code] ?? code)
          .join(t.common.listSeparator),
    if (base.startsWith('index-tts')) t.guide.emotion,
  ].join(' · ');
}

/// The download of a base model, or the way to a file the user has.
class _Install extends ConsumerWidget {
  const _Install({required this.base, required this.model});

  final String base;
  final GuideModel? model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models = ref.watch(modelsProvider).value;
    final engines = ref.watch(engineModelsProvider).value;
    if (models == null || engines == null) {
      return Center(
        child: FrostActivityIndicator(semanticLabel: t.models.reading),
      );
    }
    final variants = models.where((m) => m.baseModel == base).toList();
    final shown =
        variants.where((m) => m.phase != ModelPhase.notInstalled).firstOrNull ??
        variants.firstOrNull;
    final family = base.split('-').first;
    final engineId =
        shown?.engineId ??
        models
            .where((m) => m.baseModel.startsWith(family))
            .firstOrNull
            ?.engineId;
    final engine = engines.where((e) => e.engineId == engineId).firstOrNull;
    if (engine == null) {
      return FrostInlineBanner(
        tone: FrostBannerTone.negative,
        message: t.guide.engineMissing,
      );
    }
    final choose = Align(
      alignment: AlignmentDirectional.centerStart,
      child: FrostButton.outlined(
        label: t.models.chooseExisting,
        onPressed: () => chooseModelFile(ref, engine),
      ),
    );
    if (shown == null || shown.phase != ModelPhase.installed && model != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostTooltip(
            message: model?.engine.path ?? '',
            child: FrostInlineBanner(
              tone: model != null
                  ? FrostBannerTone.positive
                  : FrostBannerTone.info,
              message: model != null
                  ? t.models.current(
                      name: currentModelName(model!.engine, models),
                    )
                  : t.guide.noDownload(name: baseModelName(base)),
            ),
          ),
          if (model == null) choose,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(children: [ModelTile(model: shown)]),
        if (shown.phase == ModelPhase.notInstalled) ...[
          const SizedBox(height: FrostGap.related),
          choose,
        ],
      ],
    );
  }
}

class _SpeakerStep extends ConsumerWidget {
  const _SpeakerStep({
    required this.guide,
    required this.progress,
    required this.onNext,
  });

  final GuideState guide;
  final GuideProgress progress;
  final VoidCallback? onNext;

  Future<void> _addReference(BuildContext context, WidgetRef ref) async {
    final entry = await chooseReference(context, ref);
    if (entry != null && context.mounted) {
      ref.read(guideProvider.notifier).chooseReference(entry.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(guideProvider.notifier);
    final assets =
        ref.watch(assetLibraryContentProvider).value?.assets ??
        const <AssetEntry>[];
    final trained = progress.purpose == GuidePurpose.trained;
    // Only IndexTTS has condition vectors, imported from the same places.
    final conditions = guide.base?.startsWith('index-tts') ?? false;
    final lora = conditions ? t.guide.trainedOrCondition : t.guide.trained;
    final references = [
      for (final asset in assets)
        if (asset.kind == 'reference') asset,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostPicker<GuidePurpose>.cards(
          label: t.guide.stepVoice,
          value: progress.purpose,
          options: [
            FrostPickerOption(value: GuidePurpose.trained, label: lora),
            if (progress.zeroShot)
              FrostPickerOption(
                value: GuidePurpose.recording,
                label: t.guide.recording,
              ),
          ],
          onChanged: controller.choosePurpose,
        ),
        const SizedBox(height: FrostGap.group),
        if (trained) ...[
          _Choice(
            label: lora,
            assets: trainedVoices(assets, guide.base),
            value: progress.voice,
            onChanged: controller.chooseVoice,
          ),
          const SizedBox(height: FrostGap.related),
          FrostWrap(
            children: [
              FrostButton.tinted(
                label: conditions
                    ? t.training.withConditionFolder
                    : t.training.fromProject,
                onPressed: () => _importVoice(context, ref),
              ),
              FrostButton.outlined(
                label: conditions
                    ? t.training.withConditionFile
                    : t.training.fromFile,
                onPressed: () => _importVoice(context, ref, file: true),
              ),
            ],
          ),
        ],
        if (progress.needsReference) ...[
          if (trained) ...[
            const SizedBox(height: FrostGap.section),
            FrostText(
              t.guide.indexReference,
              role: FrostTextRole.callout,
              tone: FrostTextTone.secondary,
            ),
            const SizedBox(height: FrostGap.related),
          ],
          _Choice(
            label: t.guide.reference,
            assets: references,
            value: progress.reference,
            onChanged: (asset) => controller.chooseReference(asset.id),
          ),
          const SizedBox(height: FrostGap.related),
          FrostWrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FrostButton.tinted(
                label: t.library.importReference,
                icon: AppIcons.recording,
                onPressed: () => _addReference(context, ref),
              ),
              FrostText(
                t.guide.referenceHint,
                role: FrostTextRole.footnote,
                tone: FrostTextTone.secondary,
              ),
            ],
          ),
        ],
        _Next(onNext: onNext),
      ],
    );
  }
}

/// A choice among library assets, or a note that there are none yet.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.assets,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<AssetEntry> assets;
  final AssetEntry? value;
  final ValueChanged<AssetEntry> onChanged;

  @override
  Widget build(BuildContext context) => assets.isEmpty
      ? FrostText(
          t.guide.stepDone(step: label, value: t.guide.noneYet),
          role: FrostTextRole.footnote,
          tone: FrostTextTone.tertiary,
        )
      : FrostPicker<String>.menu(
          label: label,
          value: value?.id ?? '',
          options: [
            if (value == null)
              FrostPickerOption(
                value: '',
                label: t.guide.choose,
                enabled: false,
              ),
            for (final asset in assets)
              FrostPickerOption(
                value: asset.id,
                label: asset.name,
                subtitle: assetSummary(asset),
              ),
          ],
          onChanged: (id) =>
              onChanged(assets.firstWhere((asset) => asset.id == id)),
        );
}

class _ListenStep extends ConsumerStatefulWidget {
  const _ListenStep({
    required this.guide,
    required this.progress,
    required this.onHeard,
  });

  final GuideState guide;
  final GuideProgress progress;

  /// Reports whether there is a result to listen to.
  final ValueChanged<bool> onHeard;

  @override
  ConsumerState<_ListenStep> createState() => _ListenStepState();
}

class _ListenStepState extends ConsumerState<_ListenStep> {
  late final _text = TextEditingController(text: _sample());

  /// The sentence filled in last; an edited one is left alone.
  late String _filled = _text.text;
  var _working = false;
  String? _error;

  /// The failure when it is a known one, which offers ways out.
  Problem? _problem;
  String? _result;

  @override
  void didUpdateWidget(_ListenStep old) {
    super.didUpdateWidget(old);
    final sample = _sample();
    if (_text.text == _filled && sample != _filled) {
      _text.text = _filled = sample;
    }
    if (old.guide.base != widget.guide.base ||
        old.guide.voice != widget.guide.voice ||
        old.guide.reference != widget.guide.reference) {
      _error = null;
      _problem = null;
      if (_result != null) {
        _result = null;
        Future.microtask(() => widget.onHeard(false));
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _sample() {
    final language = speaksOnlyJapanese(widget.guide.base ?? '')
        ? 'ja'
        : widget.progress.reference?.language ??
              LocaleSettings.currentLocale.languageCode;
    return switch (language) {
      'zh' => t.guide.sampleZh,
      'ja' => t.guide.sampleJa,
      _ => t.guide.sampleEn,
    };
  }

  Future<void> _listen() async {
    final model = widget.progress.model!;
    final id = model.engine.engineId;
    final voices = [
      ?widget.progress.voice,
      if (widget.progress.needsReference) ?widget.progress.reference,
    ];
    setState(() {
      _working = true;
      _error = null;
      _problem = null;
      _result = null;
    });
    try {
      if (model.path case final path?) {
        await ref
            .read(engineModelsProvider.notifier)
            .use(id, model.engine.setting, path);
      }
      if (!mounted) return;
      if (!isRunning(ref.read(engineStatesProvider)[id]) &&
          !await confirmEngineStart(context, id)) {
        return;
      }
      if (!mounted) return;
      final generation = ref.read(generationProvider.notifier);
      final description = await generation.load(id);
      if (!mounted) return;
      String? result;
      if (description != null) {
        final draft = ref.read(draftProvider.notifier);
        draft
          ..selectEngine(id)
          ..setText(_text.text)
          ..replaceParams(
            id,
            voiceParams(
              description.params,
              ref.read(draftProvider).paramsFor(id),
              voices,
            ),
          );
        result = (await generation.run())?.audioPath;
        if (!mounted) return;
      }
      setState(() {
        _result = result;
        if (ref.read(generationProvider) case GenerationFailed(
          :final message,
          :final problem,
        )) {
          _error = message;
          _problem = problem;
          generation.dismiss();
        }
      });
      widget.onHeard(result != null);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) {
        setState(() => _working = false);
        // The outcome appears below the button, often outside the window.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 200),
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    final blocker = progress.model == null
        ? t.guide.needModel
        : !progress.voiceDone
        ? t.guide.needVoice
        : null;
    final generation = ref.watch(generationProvider);
    final running = _working && generation is GenerationRunning
        ? generation
        : null;
    final loading = running?.loading != null;
    final result = _result;
    final listen = blocker == null && _text.text.trim().isNotEmpty
        ? _listen
        : null;
    final chosen = progress.voice;
    final choices = trainedVoices(
      ref.watch(assetLibraryContentProvider).value?.assets ?? const [],
      widget.guide.base,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chosen != null && choices.length > 1) ...[
          FrostText(
            t.guide.usingVoice(name: chosen.name),
            role: FrostTextRole.callout,
            tone: FrostTextTone.secondary,
          ),
          const SizedBox(height: FrostGap.group),
        ],
        FrostTextField(
          key: const ValueKey('guide-text'),
          controller: _text,
          label: t.guide.text,
          minLines: 2,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: FrostGap.group),
        if (result == null || _working)
          FrostWrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FrostButton.prominent(
                label: _working && !loading
                    ? t.guide.generating
                    : t.guide.listen,
                state: _working
                    ? const FrostActionState.running()
                    : FrostActionState.idle,
                onPressed: listen,
              ),
              if (running != null)
                FrostButton.plain(
                  label: running.cancelling
                      ? t.synthesis.cancelling
                      : t.common.cancel,
                  onPressed: running.cancelling
                      ? null
                      : ref.read(generationProvider.notifier).cancel,
                )
              else if (!_working)
                FrostText(
                  blocker ?? t.guide.listenHint,
                  role: FrostTextRole.footnote,
                  tone: FrostTextTone.secondary,
                ),
            ],
          ),
        if (loading) ...[
          const SizedBox(height: FrostGap.group),
          LoadingBanner(startedAt: running!.startedAt),
        ],
        if (_problem case final problem?) ...[
          const SizedBox(height: FrostGap.group),
          EngineProblemBanner(
            engineId: progress.model!.engine.engineId,
            problem: problem,
            onRetry: _working ? null : _listen,
          ),
        ] else if (_error case final error?) ...[
          const SizedBox(height: FrostGap.group),
          FrostInlineBanner(tone: FrostBannerTone.negative, message: error),
        ],
        if (result != null && !_working) ...[
          FrostInlineBanner(
            tone: FrostBannerTone.positive,
            message: t.guide.success,
          ),
          const SizedBox(height: FrostGap.group),
          FrostWrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FrostButton.prominent(
                label: t.guide.finish,
                onPressed: ref.read(guideProvider.notifier).close,
              ),
              AudioPreviewButton(path: result),
              FrostButton.outlined(
                label: t.guide.regenerate,
                onPressed: listen,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
