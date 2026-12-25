import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/loading.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/problem.dart';
import 'package:tts_studio/engines/selection.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/guide/view.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/history/result_card.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/drop.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';

/// Loads a past result's engine, text and parameters into the form.
void reuse(WidgetRef ref, HistoryEntry entry) {
  final draft = ref.read(draftProvider.notifier);
  draft.selectEngine(entry.engineId);
  draft.setText(entry.text);
  final params = jsonObject(jsonDecode(entry.paramsJson));
  if (entry.engineId == 'qwen3tts') {
    final meta = jsonObject(jsonDecode(entry.metadataJson));
    for (final key in ['seed', 'lora_scale', 'ref_text']) {
      if (meta[key] != null) params[key] = meta[key];
    }
    if (meta['language'] != null && meta['language'] != 'auto') {
      params['language'] = meta['language'];
    }
  }
  draft.replaceParams(entry.engineId, params);
}

/// Speaks the draft with [engineId], starting the engine when needed.
Future<void> _generate(
  BuildContext context,
  WidgetRef ref,
  String engineId,
) async {
  if (ref.read(generationProvider) is GenerationRunning) return;
  try {
    final running = isRunning(ref.read(engineStatesProvider)[engineId]);
    if (!running && !await confirmEngineStart(context, engineId)) return;
    if (context.mounted) await ref.read(generationProvider.notifier).run();
  } catch (error) {
    FrostToast.error(errorText(error));
  }
}

/// What keeps the draft from being generated; null when nothing does.
String? _blocker(WidgetRef ref, String engineId) => draftBlocker(
  engineId,
  ref.watch(draftProvider.select((d) => d.text)),
  ref.watch(draftProvider.select((d) => d.paramsFor(engineId))),
  ref.watch(engineFormProvider(engineId)),
);

/// Below this content width the parameter column moves under the editor.
const _paramsBesideMinWidth = 900.0;
const _paramsColumnWidth = 360.0;

/// The text being written and the audio generated from it, with the selected
/// engine's parameters beside them.
class SynthesisPage extends ConsumerWidget {
  const SynthesisPage({required this.onOpenEngines, super.key});

  /// Shows the Engines page; the engine to show is selected before this runs.
  final VoidCallback onOpenEngines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engines = ref.watch(installedEnginesProvider).value ?? const [];
    final draft = ref.watch(draftProvider);
    if (engines.isEmpty) {
      return FrostPinnedChrome(
        chrome: FrostPageHeader(title: FrostText(t.app.synthesis)),
        body: FrostEmptyState(
          icon: AppIcons.engines,
          title: t.synthesis.noEngines,
          message: t.synthesis.noEnginesHint,
          actionLabel: t.synthesis.goToEngines,
          onAction: onOpenEngines,
        ),
      );
    }
    if (ref.watch(guideProvider).active) return const GuideView();
    final chosen = engines.any((e) => e.id == draft.engineId);
    // Null until the models are known: the first engine may not have one.
    final better = chosen
        ? null
        : ref.watch(betterEngineProvider(draft.engineId));
    final engineId = chosen ? draft.engineId! : better ?? engines.first.id;
    if (better != null) {
      Future.microtask(
        () => ref.read(draftProvider.notifier).selectEngine(engineId),
      );
    }
    void openSettings() {
      unawaited(ref.read(engineSelectionProvider.notifier).select(engineId));
      onOpenEngines();
    }

    // A dropped recording is used where the form takes one, and is in the
    // library either way.
    void imported(AssetEntry entry) {
      final specs = ref.read(engineFormProvider(engineId))?.params ?? const [];
      final values = withDefaults(
        specs,
        ref.read(draftProvider).paramsFor(engineId),
      );
      final spec = specs
          .whereType<AssetParam>()
          .where((spec) => spec.acceptsWav && spec.isVisible(values))
          .firstOrNull;
      if (spec == null) {
        FrostToast.success(t.library.imported(name: entry.name));
        return;
      }
      ref
          .read(draftProvider.notifier)
          .setParam(engineId, spec.key, entry.directory);
    }

    return ImportDrop(
      destination: Destination.synthesis,
      onRecording: imported,
      onTrained: (asset) =>
          FrostToast.success(t.library.imported(name: asset.name)),
      child: _Notices(
        engineId: engineId,
        child: FrostPinnedChrome(
          chrome: _header(context, ref, engines, engineId, openSettings),
          body: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < _paramsBesideMinWidth) {
                return _MainColumn(engineId: engineId, includeParams: true);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _MainColumn(
                      engineId: engineId,
                      includeParams: false,
                    ),
                  ),
                  const FrostDivider.pane(),
                  SizedBox(
                    width: _paramsColumnWidth,
                    child: CustomScrollView(
                      slivers: [
                        const FrostChromeSpacer(),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            FrostGap.panelInset,
                            0,
                            FrostGap.panelInset,
                            FrostGap.section,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: _ParamsSection(engineId: engineId),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  FrostPageHeader _header(
    BuildContext context,
    WidgetRef ref,
    List<EngineManifest> engines,
    String engineId,
    VoidCallback openSettings,
  ) {
    final states = ref.watch(engineStatesProvider);
    final snapshot = states[engineId];
    final selected = engines.firstWhere((e) => e.id == engineId);
    return FrostPageHeader(
      title: FrostText(t.app.synthesis),
      controls: [
        FrostToolbarItem.menu(
          label: t.common.engine,
          valueLabel: selected.name,
          priority: FrostToolbarPriority.high,
          entries: [
            for (final engine in engines)
              FrostMenuAction(
                engine.name,
                detail: engineStatus(states[engine.id]).label,
                checked: engine.id == engineId,
                onSelected: () =>
                    ref.read(draftProvider.notifier).selectEngine(engine.id),
              ),
          ],
        ),
      ],
      actions: [
        FrostToolbarItem.action(
          icon: AppIcons.start,
          label: t.common.startEngine,
          showsLabel: true,
          onPressed:
              isRunning(snapshot) ||
                  ref.watch(generationProvider) is GenerationRunning
              ? null
              : () => requestEngineStart(context, ref, engineId),
        ),
        FrostToolbarItem.action(
          icon: AppIcons.settings,
          label: t.synthesis.engineSettings,
          showsLabel: true,
          onPressed: openSettings,
        ),
      ],
    );
  }
}

/// What went wrong with the generation or the engine, over the page.
class _Notices extends ConsumerWidget {
  const _Notices({required this.engineId, required this.child});

  final String engineId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final generation = ref.watch(generationProvider);
    final snapshot = ref.watch(engineStateProvider(engineId));
    final blocked = _blocker(ref, engineId) != null;
    void generate() => unawaited(_generate(context, ref, engineId));
    final (Object?, Widget?) notice = switch ((generation, snapshot?.phase)) {
      (GenerationRunning() || GenerationFailed(seen: true), _) => (null, null),
      (GenerationFailed(:final engineId, :final problem?), _) => (
        generation,
        EngineProblemBanner(
          engineId: engineId,
          problem: problem,
          title: t.synthesis.generationFailed,
          onRetry: blocked ? null : generate,
        ),
      ),
      (GenerationFailed(:final message), _) => (
        generation,
        FrostInlineBanner(
          tone: FrostBannerTone.negative,
          title: t.synthesis.generationFailed,
          message: message,
          actionLabel: blocked ? null : t.frost.retry,
          onAction: blocked ? null : generate,
        ),
      ),
      (_, final phase?) when snapshot?.problem != null => (
        (engineId, phase, snapshot!.problem!.code, snapshot.problem!.detail),
        EngineProblemBanner(
          engineId: engineId,
          problem: snapshot.problem!,
          title: phase == EnginePhase.failed ? t.engines.problem.title : null,
          tone: phase == EnginePhase.failed
              ? FrostBannerTone.negative
              : FrostBannerTone.caution,
        ),
      ),
      (_, EnginePhase.failed) => (
        (engineId, snapshot?.message),
        FrostInlineBanner(
          tone: FrostBannerTone.negative,
          title: t.engines.problem.title,
          message: errorText(snapshot?.message ?? ''),
        ),
      ),
      _ => (null, null),
    };
    return NoticeHost(
      id: notice.$1,
      notice: notice.$2,
      onDismiss: ref.read(generationProvider.notifier).acknowledge,
      child: child,
    );
  }
}

/// The editor, its state and the recent results; in a page too narrow to show
/// the parameters beside them, fewer results with the parameters folded below.
class _MainColumn extends ConsumerWidget {
  const _MainColumn({required this.engineId, required this.includeParams});

  final String engineId;
  final bool includeParams;

  static const _limit = 30;
  static const _narrowLimit = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value ?? const <HistoryEntry>[];
    final own = history.where((e) => e.source == 'studio');
    // The next result has its place from the start of the generation.
    final next = switch (ref.watch(generationProvider)) {
      GenerationRunning(:final text?) => (text: text, failed: false),
      GenerationFailed(:final text?) => (text: text, failed: true),
      _ => null,
    };
    final recent = own
        .take((includeParams ? _narrowLimit : _limit) - (next == null ? 0 : 1))
        .toList();
    return CustomScrollView(
      slivers: [
        const FrostChromeSpacer(),
        FrostSliverContentColumn(
          sliver: SliverList.list(
            children: [
              _Editor(engineId: engineId),
              const SizedBox(height: FrostGap.section),
              FrostSectionHeader(
                title: t.synthesis.recent,
                trailing: [
                  FrostButton.plain(
                    label: t.synthesis.allResults,
                    size: FrostControlSize.compact,
                    onPressed: () => ref
                        .read(destinationProvider.notifier)
                        .go(Destination.history),
                  ),
                ],
              ),
              const SizedBox(height: FrostGap.related),
            ],
          ),
        ),
        FrostSliverContentColumn(
          sliver: SliverPadding(
            padding: const EdgeInsets.only(bottom: FrostGap.section),
            sliver: recent.isEmpty && next == null
                ? SliverToBoxAdapter(
                    child: FrostEmptyState(
                      icon: AppIcons.generate,
                      title: t.synthesis.recentEmpty,
                    ),
                  )
                : SliverList.separated(
                    itemCount: recent.length + (next == null ? 0 : 1),
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: FrostGap.group),
                    itemBuilder: (context, index) {
                      if (index == 0 && next != null) {
                        return PendingResultCard(
                          key: const ValueKey('next-result'),
                          text: next.text,
                          failed: next.failed,
                        );
                      }
                      final entry = recent[index - (next == null ? 0 : 1)];
                      return ResultCard(
                        key: ValueKey(entry.id),
                        entry: entry,
                        onReuse: () => reuse(ref, entry),
                      );
                    },
                  ),
          ),
        ),
        if (includeParams)
          FrostSliverContentColumn(
            sliver: SliverPadding(
              padding: const EdgeInsets.only(bottom: FrostGap.section),
              sliver: SliverToBoxAdapter(
                child: FrostDisclosure(
                  key: ValueKey(engineId),
                  title: t.params.title,
                  child: Padding(
                    padding: const EdgeInsets.only(top: FrostGap.group),
                    child: _ParamsSection(engineId: engineId, titled: false),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.engineId});

  final String engineId;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.text = ref.read(draftProvider).text;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(draftProvider.select((d) => d.text), (_, text) {
      if (text != _controller.text) _controller.text = text;
    });
    final engineId = widget.engineId;
    final text = ref.watch(draftProvider.select((d) => d.text));
    final snapshot = ref.watch(engineStateProvider(engineId));
    final description = ref.watch(engineFormProvider(engineId));
    final generation = ref.watch(generationProvider);
    final limit = description?.maxTextChars;
    final count = text.characters.length;
    final running = generation is GenerationRunning;
    final blocker = _blocker(ref, engineId);
    final waiting = snapshot?.waiting ?? 0;

    void generate() {
      if (blocker == null) unawaited(_generate(context, ref, engineId));
    }

    // The shortcut says why nothing happens, since the button is not in view
    // of the keys.
    void generateFromShortcut() {
      if (running) return;
      if (blocker != null) {
        FrostToast.warning(blocker);
      } else {
        generate();
      }
    }

    final generator = ref.read(generationProvider.notifier);
    // What goes on, else what keeps Generate off, else the shortcut; all in
    // the one place beside the button.
    final starting = snapshot?.phase == EnginePhase.starting;
    final (
      Widget status,
      String cancel,
      VoidCallback? onCancel,
    ) = switch (generation) {
      GenerationRunning(:final startedAt, :final loading, :final cancelling) =>
        (
          ElapsedText(
            key: ValueKey(startedAt),
            startedAt: startedAt,
            text: (time) => loading == null
                ? t.synthesis.elapsed(time: time)
                : t.synthesis.loadingModel(time: time),
          ),
          cancelling ? t.synthesis.cancelling : t.common.cancel,
          cancelling ? null : generator.cancel,
        ),
      _ when starting => (
        ElapsedText(
          key: ValueKey(engineId),
          text: (time) => t.synthesis.loadingModel(time: time),
        ),
        t.common.cancel,
        () => unawaited(
          ref
              .read(engineStatesProvider.notifier)
              .stop(engineId)
              .catchError((_) {}),
        ),
      ),
      _ => (
        FrostText(
          waiting > 0
              ? t.synthesis.queued(count: waiting)
              : blocker ?? 'Ctrl + Enter',
          role: FrostTextRole.footnote,
          tone: blocker == null
              ? FrostTextTone.tertiary
              : FrostTextTone.secondary,
          textAlign: TextAlign.end,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        '',
        null,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter, control: true):
                generateFromShortcut,
          },
          child: FrostTextField(
            key: const ValueKey('synthesis-text'),
            controller: _controller,
            focusNode: _focus,
            minLines: 10,
            maxLines: 10,
            placeholder: t.synthesis.textPlaceholder,
            onChanged: ref.read(draftProvider.notifier).setText,
          ),
        ),
        const SizedBox(height: FrostGap.related),
        Row(
          children: [
            FigureText(
              limit == null
                  ? t.synthesis.characters(n: count)
                  : '${padFigures(count, figures(limit))} / $limit',
              tone: limit != null && count > limit
                  ? FrostTextTone.negative
                  : FrostTextTone.tertiary,
            ),
            // Always present, so the row does not shift as text comes and goes.
            FrostButton.icon(
              icon: FrostIconSet.of(context).close,
              label: t.synthesis.clearText,
              size: FrostControlSize.compact,
              onPressed: text.isEmpty || running
                  ? null
                  : () => ref.read(draftProvider.notifier).setText(''),
            ),
            const SizedBox(width: FrostGap.related),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(child: status),
                  if (cancel.isNotEmpty) ...[
                    const SizedBox(width: FrostGap.related),
                    FrostButton.plain(
                      key: const ValueKey('cancel-generation'),
                      label: cancel,
                      labelWidget: SteadyLabel(
                        cancel,
                        others: [t.common.cancel, t.synthesis.cancelling],
                      ),
                      icon: AppIcons.stop,
                      onPressed: onCancel,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: FrostGap.related),
            FrostButton.prominent(
              key: const ValueKey('generate'),
              label: t.synthesis.generate,
              icon: AppIcons.generate,
              tooltip: running ? null : blocker ?? 'Ctrl + Enter',
              state: running
                  ? const FrostActionState.running()
                  : FrostActionState.idle,
              onPressed: blocker == null && !running ? generate : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// The selected engine's parameters with refresh, presets and reset.
class _ParamsSection extends ConsumerStatefulWidget {
  const _ParamsSection({required this.engineId, this.titled = true});

  final String engineId;

  /// Whether it names itself; a disclosure around it already does.
  final bool titled;

  @override
  ConsumerState<_ParamsSection> createState() => _ParamsSectionState();
}

class _ParamsSectionState extends ConsumerState<_ParamsSection> {
  Future<void> _refresh() async {
    try {
      if (ref.read(engineDescriptionProvider(widget.engineId)) != null) {
        await refreshEngine(id: widget.engineId);
      }
      await ref.read(assetLibraryContentProvider.notifier).reload();
      FrostToast.success(t.params.refreshed);
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final description = ref.watch(engineFormProvider(widget.engineId));
    final params = ref.watch(
      draftProvider.select((d) => d.paramsFor(widget.engineId)),
    );
    final live = ref.watch(engineDescriptionProvider(widget.engineId)) != null;
    final issues = <String>[];
    if (description != null) {
      final assets = ref.watch(assetLibraryContentProvider).value?.assets;
      final values = withDefaults(description.params, params);
      // Only a running engine tells which parameters its model takes.
      for (final key in live ? engineValues(params).keys : <String>[]) {
        if (!description.params.any((s) => s.key == key)) issues.add(key);
      }
      if (widget.engineId == 'qwen3tts' &&
          values['lora'] != '' &&
          !values.containsKey('semantic_reference')) {
        issues.add(t.params.unsupportedReference);
      }
      for (final spec in description.params.whereType<AssetParam>()) {
        final value = values[spec.key];
        if (!spec.isVisible(values) ||
            value is! String ||
            value.isEmpty ||
            assets == null) {
          continue;
        }
        final asset = assets.where((a) => a.directory == value).firstOrNull;
        if (asset == null
            ? !File(value).existsSync() && !Directory(value).existsSync()
            : (asset.model != null &&
                  description.model != null &&
                  asset.model != description.model)) {
          issues.add(spec.title);
        }
      }
    }
    final issue = issues.isEmpty
        ? null
        : t.params.incompatible(fields: issues.join(', '));
    final generationRunning =
        ref.watch(generationProvider) is GenerationRunning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The buttons move below the title where both do not fit.
        Wrap(
          alignment: widget.titled
              ? WrapAlignment.spaceBetween
              : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.titled)
              FrostText(t.params.title, role: FrostTextRole.headline),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FrostButton.icon(
                  icon: FrostIconSet.of(context).refresh,
                  label: t.params.refresh,
                  size: FrostControlSize.compact,
                  onPressed: description == null ? null : _refresh,
                ),
                _PresetMenu(
                  engineId: widget.engineId,
                  params: params,
                  enabled: description != null,
                ),
                FrostButton.plain(
                  label: t.params.resetAll,
                  size: FrostControlSize.compact,
                  onPressed: description == null
                      ? null
                      : () => replaceParamsWithUndo(
                          ref,
                          widget.engineId,
                          const {},
                          t.params.allReset,
                        ),
                ),
              ],
            ),
          ],
        ),
        // Its line is there whether or not something is incompatible.
        Steady(
          reserve: const [FigureText(' ')],
          child: issue == null
              ? null
              : FrostTooltip(
                  message: issue,
                  child: FigureText(issue, tone: FrostTextTone.caution),
                ),
        ),
        if (description == null)
          _ParamsNote(title: t.params.waiting, message: t.params.waitingHint)
        else if (description.params.isEmpty)
          _ParamsNote(title: t.params.none)
        else ...[
          ParamForm(
            specs: description.params,
            groups: description.groups,
            values: withDefaults(description.params, params),
            enabled: !generationRunning,
            onChanged: (key, value) => ref
                .read(draftProvider.notifier)
                .setParam(widget.engineId, key, value),
          ),
        ],
      ],
    );
  }
}

class _PresetMenu extends ConsumerWidget {
  const _PresetMenu({
    required this.engineId,
    required this.params,
    required this.enabled,
  });

  final String engineId;
  final Json params;
  final bool enabled;

  /// Saves [next]; false, with the error shown, when that fails.
  Future<bool> _save(WidgetRef ref, StudioSettings next) async {
    try {
      await ref.read(settingsProvider.notifier).save(next);
      return true;
    } catch (error) {
      FrostToast.error(errorText(error));
      return false;
    }
  }

  Future<void> _delete(WidgetRef ref, Preset preset) async {
    final settings = ref.read(settingsProvider);
    final presets = settings.presets(engineId);
    final saved = await _save(
      ref,
      settings.withPresets(
        engineId,
        presets.where((s) => s.name != preset.name).toList(),
      ),
    );
    if (!saved) return;
    FrostToast.success(
      t.params.presetDeleted(name: preset.name),
      actionLabel: t.common.undo,
      onAction: () => _save(
        ref,
        ref.read(settingsProvider).withPresets(engineId, [
          ...ref.read(settingsProvider).presets(engineId),
          preset,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final presets = settings.presets(engineId);
    return FrostMenuAnchor(
      entries: [
        if (presets.isNotEmpty) ...[
          FrostMenuSection(
            header: t.params.applyPreset,
            entries: [
              for (final preset in presets)
                FrostMenuAction(
                  styleLabel(preset),
                  onSelected: () async {
                    final style = await openStyle(ref, engineId, preset);
                    if (style == null || !context.mounted) return;
                    replaceParamsWithUndo(
                      ref,
                      engineId,
                      style.params,
                      t.params.presetApplied(name: preset.name),
                    );
                  },
                ),
            ],
          ),
          FrostMenuSubmenu(
            t.production.relink,
            entries: [
              for (final preset in presets)
                FrostMenuAction(
                  styleLabel(preset),
                  onSelected: () =>
                      openStyle(ref, engineId, preset, edit: true),
                ),
            ],
          ),
          for (final preset in presets)
            if (preset.params['_preview'] case final String clip
                when File(clip).existsSync())
              FrostMenuAction(
                '▶ ${styleLabel(preset)}',
                onSelected: () =>
                    ref.read(playbackProvider.notifier).toggle(clip),
              ),
          FrostMenuSubmenu(
            t.params.deletePreset,
            leading: FrostGlyph.icon(FrostIconSet.of(context).delete),
            entries: [
              for (final preset in presets)
                FrostMenuAction(
                  preset.name,
                  destructive: true,
                  onSelected: () => _delete(ref, preset),
                ),
            ],
          ),
          const FrostMenuDivider(),
        ],
        FrostMenuAction(
          t.params.saveAsPreset,
          leading: FrostGlyph.icon(FrostIconSet.of(context).add),
          onSelected: () => openStyle(
            ref,
            engineId,
            Preset(name: '', params: params),
            create: true,
          ),
        ),
      ],
      builder: (context, focus, toggle) => FrostButton.icon(
        icon: AppIcons.presets,
        label: t.params.presets,
        size: FrostControlSize.compact,
        onPressed: enabled ? toggle : null,
      ),
    );
  }
}

/// Replaces [engineId]'s draft parameters with [values] and says so, with a
/// way back to the parameters before.
void replaceParamsWithUndo(
  WidgetRef ref,
  String engineId,
  Json values,
  String message,
) {
  final draft = ref.read(draftProvider.notifier);
  final before = ref.read(draftProvider).paramsFor(engineId);
  draft.replaceParams(engineId, values);
  FrostToast.success(
    message,
    actionLabel: t.common.undo,
    onAction: () => draft.replaceParams(engineId, before),
  );
}

/// Why the parameter column has no fields; quiet, since it sits beside the
/// editor rather than filling a page.
class _ParamsNote extends StatelessWidget {
  const _ParamsNote({required this.title, this.message});
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FrostText(
        title,
        role: FrostTextRole.callout,
        tone: FrostTextTone.secondary,
      ),
      if (message case final message?) ...[
        const SizedBox(height: FrostGap.inline),
        FrostText(
          message,
          role: FrostTextRole.footnote,
          tone: FrostTextTone.secondary,
        ),
      ],
    ],
  );
}
