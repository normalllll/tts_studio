import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/loading.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/problem.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/guide/cards.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/drop.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/page.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart' show EnginePhase;
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/training.dart' show baseModels;
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/training/entry.dart' show baseModelName;
import 'package:tts_studio/training/import_dialog.dart';
import 'package:tts_studio/ui/custom/setup_steps.dart';
import 'package:tts_studio/ui/custom/waveform.dart';

/// The way to the first spoken sentence, in three steps: a base model, a LoRA
/// model or reference audio, and listening. The steps, the title and the
/// buttons keep their places; the current step shows between them. A step is
/// done when what it needs is on the disk.
class GuideView extends ConsumerStatefulWidget {
  const GuideView({super.key});

  @override
  ConsumerState<GuideView> createState() => _GuideViewState();
}

class _GuideViewState extends ConsumerState<GuideView> {
  /// The step on screen, null until it is known where the user left off.
  /// Only the user changes it after that.
  int? _step;

  late final _text = TextEditingController(text: _sample());

  /// The sentence filled in last; an edited one is left alone.
  late String _filled = _text.text;
  var _working = false;
  String? _error;

  /// The failure when it is a known one, which offers ways out.
  Problem? _problem;
  String? _result;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static int _next(GuideProgress progress) => progress.model == null
      ? 0
      : progress.speakerDone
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

  String _sample() {
    final language = speaksOnlyJapanese(ref.read(guideProvider).base ?? '')
        ? 'ja'
        : ref.read(guideProgressProvider).reference?.language ??
              LocaleSettings.currentLocale.languageCode;
    return switch (language) {
      'zh' => t.guide.sampleZh,
      'ja' => t.guide.sampleJa,
      _ => t.guide.sampleEn,
    };
  }

  Future<void> _listen() async {
    final progress = ref.read(guideProgressProvider);
    final model = progress.model!;
    final id = model.engine.engineId;
    final chosen = [
      ?progress.lora,
      if (progress.needsReference) ?progress.reference,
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
            assetParams(
              description.params,
              ref.read(draftProvider).paramsFor(id),
              chosen,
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
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = ref.watch(guideProvider);
    final progress = ref.watch(guideProgressProvider);
    final tutorial = tutorialFrom(ref.watch(tutorialsProvider));
    // Another choice makes the result one of something else.
    ref.listen(
      guideProvider.select(
        (guide) => (guide.base, guide.lora, guide.reference),
      ),
      (_, _) => setState(() {
        final sample = _sample();
        if (_text.text == _filled) _text.text = _filled = sample;
        _error = _problem = _result = null;
      }),
    );
    final known = [
      ref.watch(modelsProvider),
      ref.watch(engineModelsProvider),
      ref.watch(installedEnginesProvider),
      ref.watch(assetLibraryContentProvider),
    ].every((value) => value.hasValue || value.hasError);
    final next = _next(progress);
    if (known) _step ??= next;
    final step = _step;
    final skip = ref.read(guideProvider.notifier).close;
    final recording = progress.needsReference ? progress.reference?.name : null;
    final steps = [
      SetupStep(
        label: t.guide.stepModel,
        done: progress.model != null,
        value: guide.base == null ? null : baseModelName(guide.base!),
        values: [for (final base in baseModels()) base.name],
      ),
      SetupStep(
        label: t.guide.stepSpeaker,
        done: progress.speakerDone,
        value: [?progress.lora?.name, ?recording].join(' + '),
      ),
      SetupStep(label: t.guide.stepListen, done: _result != null),
    ];
    Widget title(int index) => FrostText(
      '${index + 1}. ${steps[index].label}',
      role: FrostTextRole.title2,
    );
    // The engine speaks, but without the graphics card.
    final engineId = progress.model?.engine.engineId;
    final engine = engineId == null
        ? null
        : ref.watch(engineStateProvider(engineId));
    final limit = engine?.phase == EnginePhase.ready ? engine?.problem : null;
    final (Object?, Widget?) notice = switch ((_problem, _error)) {
      (final problem?, _) => (
        problem,
        EngineProblemBanner(
          engineId: progress.model!.engine.engineId,
          problem: problem,
          onRetry: _working ? null : _listen,
        ),
      ),
      (_, final error?) => (
        error,
        FrostInlineBanner(tone: FrostBannerTone.negative, message: error),
      ),
      _ when limit != null && !_working => (
        (engineId, limit.code, limit.detail),
        EngineProblemBanner(
          engineId: engineId!,
          problem: limit,
          tone: FrostBannerTone.caution,
        ),
      ),
      _ => (null, null),
    };
    Widget page(List<Widget> children) => SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return ImportDrop(
      destination: Destination.synthesis,
      onRecording: _imported,
      onTrained: ref.read(guideProvider.notifier).chooseLora,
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
        body: SafeArea(
          child: FrostContentColumn(
            maxWidth: FrostMetrics.readingMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SetupSteps(
                  steps: steps,
                  current: step ?? 0,
                  onSelected: (index) => step == null || index > next
                      ? null
                      : () => setState(() => _step = index),
                ),
                const SizedBox(height: FrostGap.group),
                Steady(
                  alignment: AlignmentDirectional.topStart,
                  reserve: [for (var i = 0; i < steps.length; i++) title(i)],
                  child: title(step ?? 0),
                ),
                const SizedBox(height: FrostGap.group),
                // Problems lie over the step, never over the buttons.
                Expanded(
                  child: NoticeHost(
                    id: notice.$1,
                    notice: notice.$2,
                    child: step == null
                        ? const SizedBox.shrink()
                        : IndexedStack(
                            index: step,
                            sizing: StackFit.expand,
                            children: [
                              page([
                                _ModelStep(guide: guide, progress: progress),
                              ]),
                              page([
                                _SpeakerStep(guide: guide, progress: progress),
                              ]),
                              page([
                                _ListenStep(
                                  guide: guide,
                                  progress: progress,
                                  text: _text,
                                  result: _working ? null : _result,
                                  onChanged: () => setState(() {}),
                                ),
                              ]),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: FrostGap.group),
                _bar(guide, progress, step ?? 0),
                const SizedBox(height: FrostGap.section),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// What is missing or going on, and the button that goes on with it; the
  /// button stays in one place and keeps its size through every step.
  Widget _bar(GuideState guide, GuideProgress progress, int step) {
    final generation = ref.watch(generationProvider);
    final running = _working && generation is GenerationRunning
        ? generation
        : null;
    final result = _working ? null : _result;
    final ready = progress.model != null && progress.speakerDone;
    final listen = ready && !_working && _text.text.trim().isNotEmpty
        ? _listen
        : null;
    final done = step == 0 ? progress.model != null : progress.speakerDone;
    final (String label, VoidCallback? action) = switch (step) {
      2 when result != null => (
        t.guide.finish,
        ref.read(guideProvider.notifier).close,
      ),
      2 => (t.guide.listen, listen),
      _ => (t.guide.next, done ? () => setState(() => _step = step + 1) : null),
    };
    final Widget status;
    if (step == 2 && running != null) {
      status = FrostTooltip(
        message: t.guide.listenHint,
        child: ElapsedText(
          key: ValueKey(running.startedAt),
          startedAt: running.startedAt,
          text: (time) => running.loading == null
              ? t.synthesis.elapsed(time: time)
              : t.synthesis.loadingModel(time: time),
        ),
      );
    } else {
      status = FigureText(switch (step) {
        0 when guide.base == null => t.guide.chooseModel,
        0 when !done => t.guide.installModel,
        1 when !done => t.guide.chooseSpeaker,
        2 when progress.model == null => t.guide.needModel,
        2 when !progress.speakerDone => t.guide.needSpeaker,
        2 when result != null => t.guide.success,
        2 when !_working => t.guide.listenHint,
        _ => '',
      }, maxLines: 2);
    }
    final cancelling = running?.cancelling ?? false;
    final again = FrostButton.outlined(
      label: t.guide.regenerate,
      onPressed: listen,
    );
    Widget cancel(String label) => FrostButton.plain(
      label: label,
      onPressed: cancelling || running == null
          ? null
          : ref.read(generationProvider.notifier).cancel,
    );
    final said = Steady(
      reserve: const [FigureText('\n', maxLines: 2)],
      child: status,
    );
    final buttons = [
      Steady(
        alignment: AlignmentDirectional.centerEnd,
        reserve: [
          again,
          cancel(t.common.cancel),
          cancel(t.synthesis.cancelling),
        ],
        child: step != 2
            ? null
            : _working
            ? cancel(cancelling ? t.synthesis.cancelling : t.common.cancel)
            : result != null
            ? again
            : null,
      ),
      const SizedBox(width: FrostGap.related),
      FrostButton.prominent(
        key: const ValueKey('guide-next'),
        label: label,
        labelWidget: SteadyLabel(
          label,
          others: [t.guide.next, t.guide.listen, t.guide.finish],
        ),
        state: _working && step == 2
            ? const FrostActionState.running()
            : FrostActionState.idle,
        onPressed: action,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) =>
          box.maxWidth < MediaQuery.textScalerOf(context).scale(560)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                said,
                const SizedBox(height: FrostGap.related),
                Wrap(
                  alignment: WrapAlignment.end,
                  runSpacing: FrostGap.related,
                  children: buttons,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: said),
                const SizedBox(width: FrostGap.group),
                ...buttons,
              ],
            ),
    );
  }
}

/// Lets the user pick LoRA models and continues with the first of them.
Future<void> _importLora(
  BuildContext context,
  WidgetRef ref, {
  bool file = false,
}) async {
  final imported = await chooseTraining(context, file: file);
  if (imported.isNotEmpty && context.mounted) {
    ref.read(guideProvider.notifier).chooseLora(imported.first);
  }
}

class _ModelStep extends ConsumerWidget {
  const _ModelStep({required this.guide, required this.progress});

  final GuideState guide;
  final GuideProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(guideProvider.notifier);
    final models = ref.watch(modelsProvider).value ?? const <ModelEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceCards<String>(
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
        const SizedBox(height: FrostGap.group),
        FrostWrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FrostButton.outlined(
              label: t.guide.identify,
              onPressed: () => _importLora(context, ref),
            ),
            FrostText(
              t.guide.modelUnknown,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
            ),
          ],
        ),
        if (guide.base case final base?) ...[
          const SizedBox(height: FrostGap.group),
          _Install(base: base, model: progress.model),
        ],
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
    final name = baseModelName(base);
    final own = model;
    final Widget card;
    if (engine == null) {
      card = _ModelNote(
        name: name,
        text: t.guide.engineMissing,
        tone: FrostTextTone.negative,
      );
    } else if (shown != null &&
        (shown.phase == ModelPhase.installed || own == null)) {
      card = ModelTile(key: ValueKey(shown.id), model: shown, others: models);
    } else if (own != null) {
      card = FrostTooltip(
        message: own.engine.path,
        child: _ModelNote(
          name: name,
          inUse: true,
          text: shown == null ? null : localized(shown.descriptionJson),
          note: t.models.userFile(name: p.basename(own.engine.path)),
        ),
      );
    } else {
      card = _ModelNote(
        name: name,
        text: t.guide.noDownload(name: name),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostGroupedSection(
          children: [
            Steady(
              reserve: const [_TallestCard()],
              child: Positioned.fill(child: card),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.related),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FrostButton.outlined(
            label: t.models.chooseExisting,
            onPressed: engine == null
                ? null
                : () => chooseModelFile(ref, engine),
          ),
        ),
      ],
    );
  }
}

/// The room for the card of any base model, so another choice moves nothing.
/// A [ModelTile] is as tall in every state of its installation, so this does
/// not follow the progress of a download.
class _TallestCard extends ConsumerWidget {
  const _TallestCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(modelsProvider.select((models) => models.value?.length));
    final models = ref.read(modelsProvider).value ?? const <ModelEntry>[];
    return Stack(
      children: [
        if (models.isNotEmpty) ModelTile(model: models.first, others: models),
        for (final model in models)
          _ModelNote(
            name: model.name,
            text: localized(model.descriptionJson),
            note: '',
          ),
        for (final base in baseModels()) ...[
          _ModelNote(
            name: base.name,
            text: t.guide.noDownload(name: base.name),
          ),
          _ModelNote(name: base.name, text: t.guide.engineMissing),
        ],
      ],
    );
  }
}

/// A base model without an installation to show, laid out like a [ModelTile].
class _ModelNote extends StatelessWidget {
  const _ModelNote({
    required this.name,
    this.inUse = false,
    this.text,
    this.tone = FrostTextTone.secondary,
    this.note,
  });

  final String name;
  final bool inUse;
  final String? text;
  final FrostTextTone tone;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final badge = FrostBadge(
      label: t.models.inUse,
      tone: FrostBadgeTone.positive,
    );
    return Padding(
      padding: EdgeInsets.all(FrostGap.of(context).rowInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: FrostText(
                  name,
                  role: FrostTextRole.rowTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FrostGap.related),
              Steady(reserve: [badge], child: inUse ? badge : null),
            ],
          ),
          if (text case final text?) ...[
            const SizedBox(height: FrostGap.inline),
            FrostText(text, role: FrostTextRole.callout, tone: tone),
          ],
          if (note case final note?) ...[
            const SizedBox(height: FrostGap.inline),
            FrostText(
              note,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.tertiary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// The two purposes work like tabs: each shows only what it needs, starting
/// in the same place. A choice that another purpose does not need is left out.
class _SpeakerStep extends ConsumerWidget {
  const _SpeakerStep({required this.guide, required this.progress});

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
    final trained = progress.purpose == GuidePurpose.trained;
    // Only IndexTTS has condition vectors, imported from the same places.
    final conditions = guide.base?.startsWith('index-tts') ?? false;
    final lora = conditions ? t.guide.trainedOrCondition : t.guide.trained;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceCards<GuidePurpose>(
          label: t.guide.stepSpeaker,
          value: progress.purpose,
          otherLabels: [
            t.guide.trained,
            t.guide.trainedOrCondition,
            t.guide.recording,
          ],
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
            assets: trainedAssets(assets, guide.base),
            value: progress.lora,
            onChanged: controller.chooseLora,
          ),
          const SizedBox(height: FrostGap.related),
          FrostWrap(
            children: [
              FrostButton.tinted(
                label: conditions
                    ? t.training.withConditionFolder
                    : t.training.fromProject,
                onPressed: () => _importLora(context, ref),
              ),
              FrostButton.outlined(
                label: conditions
                    ? t.training.withConditionFile
                    : t.training.fromFile,
                onPressed: () => _importLora(context, ref, file: true),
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
            assets: [
              for (final asset in assets)
                if (asset.kind == 'reference') asset,
            ],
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
      ],
    );
  }
}

/// A choice among library assets; it says so when there are none yet. A long
/// name takes more lines, for which there is room before it is chosen.
class _Choice extends ConsumerStatefulWidget {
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
  ConsumerState<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends ConsumerState<_Choice> {
  /// The asset with the longest name so far; its room stays when the asset is
  /// gone, so what is below does not move up.
  AssetEntry? _longest;

  static int _length(AssetEntry asset) => asset.name.runes.fold(
    0,
    // Chinese and Japanese characters are about twice as wide.
    (length, rune) => length + (rune < 0x2E80 ? 1 : 2),
  );

  @override
  Widget build(BuildContext context) {
    final library =
        ref.watch(assetLibraryContentProvider).value?.assets ??
        const <AssetEntry>[];
    for (final asset in library) {
      final longest = _longest;
      if (longest == null || _length(asset) > _length(longest)) {
        _longest = asset;
      }
    }
    final longest = _longest;
    return Steady(
      alignment: AlignmentDirectional.topStart,
      reserve: [
        if (longest != null) _picker([longest], longest),
      ],
      child: _picker(widget.assets, widget.value),
    );
  }

  Widget _picker(List<AssetEntry> assets, AssetEntry? value) =>
      FrostPicker<String>.menu(
        label: widget.label,
        value: value?.id ?? '',
        options: [
          if (value == null)
            FrostPickerOption(
              value: '',
              label: assets.isEmpty ? t.guide.noneYet : t.guide.choose,
              enabled: false,
            ),
          for (final asset in assets)
            FrostPickerOption(
              value: asset.id,
              label: asset.name,
              subtitle: assetSummary(asset),
            ),
        ],
        onChanged: assets.isEmpty
            ? null
            : (id) => widget.onChanged(
                assets.firstWhere((asset) => asset.id == id),
              ),
      );
}

class _ListenStep extends ConsumerWidget {
  const _ListenStep({
    required this.guide,
    required this.progress,
    required this.text,
    required this.result,
    required this.onChanged,
  });

  final GuideState guide;
  final GuideProgress progress;
  final TextEditingController text;

  /// The recording to listen to; null while there is none.
  final String? result;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = this.result;
    final playback = ref.watch(playbackProvider);
    final active = result != null && playback.path == result;
    final playing = active && playback.playing;
    final icons = FrostIconSet.of(context);
    final chosen = progress.lora;
    final choices = trainedAssets(
      ref.watch(assetLibraryContentProvider).value?.assets ?? const [],
      guide.base,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chosen != null && choices.length > 1) ...[
          FrostText(
            t.guide.usingLora(name: chosen.name),
            role: FrostTextRole.callout,
            tone: FrostTextTone.secondary,
          ),
          const SizedBox(height: FrostGap.group),
        ],
        FrostTextField(
          key: const ValueKey('guide-text'),
          controller: text,
          label: t.guide.text,
          minLines: 4,
          maxLines: 4,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: FrostGap.group),
        // The player is there before there is anything to play.
        Row(
          children: [
            FrostButton.iconFilled(
              icon: playing ? icons.pause : icons.play,
              label: playing ? t.common.pause : t.common.play,
              onPressed: result == null
                  ? null
                  : () => ref.read(playbackProvider.notifier).toggle(result),
            ),
            const SizedBox(width: FrostGap.group),
            Expanded(
              child: result == null
                  ? const SizedBox(height: Waveform.height)
                  : Waveform(
                      path: result,
                      progress: playback.progress,
                      active: active,
                    ),
            ),
          ],
        ),
      ],
    );
  }
}
