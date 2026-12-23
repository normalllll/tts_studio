import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/problem.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/page.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/params/param_form.dart' show AudioPreviewButton;
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart' show baseModels;
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/training/import_dialog.dart';
import 'package:tts_studio/training/voice.dart' show baseModelName;
import 'package:tts_studio/ui/custom/setup_steps.dart';

/// The way to the first spoken sentence, in three steps: a model, a voice,
/// and listening. A step is done when what it needs is on the disk.
class GuideView extends ConsumerWidget {
  const GuideView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guide = ref.watch(guideProvider);
    final progress = ref.watch(guideProgressProvider);
    final tutorial = tutorialFrom(ref.watch(tutorialsProvider));
    return FrostPinnedChrome(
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
          FrostToolbarItem.action(
            icon: FrostIconSet.of(context).close,
            label: t.guide.skip,
            showsLabel: true,
            priority: FrostToolbarPriority.high,
            onPressed: ref.read(guideProvider.notifier).close,
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          const FrostChromeSpacer(),
          FrostSliverContentColumn(
            maxWidth: FrostMetrics.readingMaxWidth,
            sliver: SliverPadding(
              padding: const EdgeInsets.only(bottom: FrostGap.section),
              // Kept whole: a lazy list would drop the running last step when it
              // scrolls out of view.
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SetupSteps(
                      steps: [
                        (t.guide.stepModel, progress.model != null),
                        (t.guide.stepVoice, progress.voiceDone),
                        (t.guide.stepListen, false),
                      ],
                    ),
                    const SizedBox(height: FrostGap.section),
                    _ModelStep(guide: guide, progress: progress),
                    if (guide.purpose != null) ...[
                      const SizedBox(height: FrostGap.section),
                      _VoiceStep(guide: guide, progress: progress),
                      const SizedBox(height: FrostGap.section),
                      _ListenStep(guide: guide, progress: progress),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lets the user pick trained voices and continues with the first of them.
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
  const _ModelStep({required this.guide, required this.progress});

  final GuideState guide;
  final GuideProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(guideProvider.notifier);
    final trained = guide.purpose == GuidePurpose.trained;
    return SectionCard(
      title: '1. ${t.guide.stepModel}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostText(t.guide.purpose, role: FrostTextRole.callout),
          const SizedBox(height: FrostGap.related),
          FrostPicker<GuidePurpose>.cards(
            label: t.guide.purpose,
            value: guide.purpose,
            options: [
              FrostPickerOption(
                value: GuidePurpose.trained,
                label: t.guide.trained,
                subtitle: t.guide.trainedHint,
              ),
              FrostPickerOption(
                value: GuidePurpose.recording,
                label: t.guide.recording,
                subtitle: t.guide.recordingHint,
              ),
            ],
            onChanged: controller.choosePurpose,
          ),
          if (guide.purpose == null) ...[
            const SizedBox(height: FrostGap.group),
            FrostText(
              t.guide.nothing,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
            ),
          ] else ...[
            const SizedBox(height: FrostGap.section),
            FrostText(
              trained ? t.guide.modelTrained : t.guide.modelRecording,
              role: FrostTextRole.callout,
            ),
            const SizedBox(height: FrostGap.related),
            FrostPicker<String>.cards(
              label: trained ? t.guide.modelTrained : t.guide.modelRecording,
              value: guide.base,
              options: [
                if (trained)
                  for (final base in baseModels())
                    FrostPickerOption(value: base.id, label: base.name)
                else
                  for (final (index, id) in recordingBases.indexed)
                    FrostPickerOption(
                      value: id,
                      label: baseModelName(id),
                      subtitle: index == 0
                          ? t.guide.recommended
                          : t.guide.emotion,
                    ),
              ],
              onChanged: controller.chooseBase,
            ),
            if (trained && guide.base == null) ...[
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
          ],
        ],
      ),
    );
  }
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
      child: FrostButton.plain(
        label: t.models.existing,
        onPressed: () => chooseModelFile(ref, engine),
      ),
    );
    if (shown == null || shown.phase != ModelPhase.installed && model != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostInlineBanner(
            tone: model != null
                ? FrostBannerTone.positive
                : FrostBannerTone.info,
            message: model != null
                ? t.models.current(path: model!.path ?? model!.engine.path)
                : t.guide.noDownload(name: baseModelName(base)),
          ),
          if (model == null) choose,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(children: [ModelTile(model: shown)]),
        if (shown.phase == ModelPhase.notInstalled) choose,
      ],
    );
  }
}

class _VoiceStep extends ConsumerWidget {
  const _VoiceStep({required this.guide, required this.progress});

  final GuideState guide;
  final GuideProgress progress;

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
    final trained = guide.purpose == GuidePurpose.trained;
    final voices = trainedVoices(assets, guide.base);
    final references = [
      for (final asset in assets)
        if (asset.kind == 'reference') asset,
    ];
    return SectionCard(
      title: '2. ${t.guide.stepVoice}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (trained) ...[
            FrostText(
              t.guide.voiceTrained,
              role: FrostTextRole.callout,
              tone: FrostTextTone.secondary,
            ),
            const SizedBox(height: FrostGap.group),
            _Choice(
              label: t.guide.voiceChosen,
              assets: voices,
              value: progress.voice,
              onChanged: controller.chooseVoice,
            ),
            const SizedBox(height: FrostGap.related),
            FrostWrap(
              children: [
                FrostButton.tinted(
                  label: t.guide.importVoice,
                  onPressed: () => _importVoice(context, ref),
                ),
                FrostButton.outlined(
                  label: t.guide.importFile,
                  onPressed: () => _importVoice(context, ref, file: true),
                ),
              ],
            ),
          ],
          if (progress.needsReference) ...[
            if (trained) const SizedBox(height: FrostGap.section),
            FrostText(
              trained
                  ? '${t.guide.indexReference} ${t.guide.referenceHint}'
                  : t.guide.referenceHint,
              role: FrostTextRole.callout,
              tone: FrostTextTone.secondary,
            ),
            const SizedBox(height: FrostGap.group),
            _Choice(
              label: t.guide.reference,
              assets: references,
              value: progress.reference,
              onChanged: (asset) => controller.chooseReference(asset.id),
            ),
            const SizedBox(height: FrostGap.related),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FrostButton.tinted(
                label: t.guide.addReference,
                onPressed: () => _addReference(context, ref),
              ),
            ),
          ],
        ],
      ),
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
          '$label: ${t.guide.noneYet}',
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
  const _ListenStep({required this.guide, required this.progress});

  final GuideState guide;
  final GuideProgress progress;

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
      _result = null;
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
      if (ref.read(outdatedEnginesProvider).contains(id)) {
        await ref.read(engineStatesProvider.notifier).stop(id);
      }
      if (!mounted) return;
      if (!isRunning(ref.read(engineStatesProvider)[id])) {
        await requestEngineStart(context, ref, id);
        if (!mounted) return;
      }
      final snapshot = await ref
          .read(engineStatesProvider.notifier)
          .settled(id);
      if (!mounted) return;
      final description = ref.read(engineDescriptionProvider(id));
      if (snapshot?.phase != EnginePhase.ready || description == null) {
        setState(() {
          _error = snapshot?.message ?? t.synthesis.engineNotReady;
          _problem = snapshot?.problem;
        });
        return;
      }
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
      final entry = await ref.read(generationProvider.notifier).run();
      if (!mounted) return;
      setState(() {
        _result = entry?.audioPath;
        if (ref.read(generationProvider) case GenerationFailed(
          :final message,
          :final problem,
        )) {
          _error = message;
          _problem = problem;
        }
      });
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
    final generating = ref.watch(generationProvider) is GenerationRunning;
    final result = _result;
    return SectionCard(
      title: '3. ${t.guide.stepListen}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostTextField(
            key: const ValueKey('guide-text'),
            controller: _text,
            label: t.guide.text,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: FrostGap.group),
          FrostWrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FrostButton.prominent(
                label: _working
                    ? generating
                          ? t.guide.generating
                          : t.guide.starting
                    : t.guide.listen,
                state: _working
                    ? const FrostActionState.running()
                    : FrostActionState.idle,
                onPressed: blocker == null && _text.text.trim().isNotEmpty
                    ? _listen
                    : null,
              ),
              FrostText(
                blocker ?? (result == null ? t.guide.listenHint : ''),
                role: FrostTextRole.footnote,
                tone: FrostTextTone.secondary,
              ),
            ],
          ),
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
          if (result != null) ...[
            const SizedBox(height: FrostGap.group),
            FrostInlineBanner(
              tone: FrostBannerTone.positive,
              message: t.guide.success,
            ),
            const SizedBox(height: FrostGap.related),
            Row(
              children: [
                AudioPreviewButton(path: result),
                FrostText(t.guide.again, role: FrostTextRole.callout),
                const Spacer(),
                FrostButton.tinted(
                  label: t.guide.finish,
                  onPressed: ref.read(guideProvider.notifier).close,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
