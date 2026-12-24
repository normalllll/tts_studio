import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/loading.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/problem.dart';
import 'package:tts_studio/engines/selection.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/engines/status_view.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/logs/log_panel.dart' show copyLogLines;
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/ui/custom/log_lines.dart';

const _defaultListWidth = 300.0;

/// The installed engines beside the selected engine's state and settings.
class EnginesPage extends ConsumerStatefulWidget {
  const EnginesPage({super.key});

  @override
  ConsumerState<EnginesPage> createState() => _EnginesPageState();
}

class _EnginesPageState extends ConsumerState<EnginesPage> {
  /// What the last scan found, once there was one after startup.
  List<String>? _problems;

  /// Whether the detail is open as a page when the split is compact.
  bool _open = false;

  Future<void> _rescan() async {
    try {
      final problems = await ref
          .read(installedEnginesProvider.notifier)
          .rescan();
      if (!mounted) return;
      setState(() => _problems = problems);
      if (problems.isEmpty) FrostToast.success(t.engines.rescanned);
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final engines = ref.watch(installedEnginesProvider);
    final list = engines.value ?? const <EngineManifest>[];
    final problems =
        _problems ??
        ref.watch(startupProvider).value?.engineProblems ??
        const <String>[];
    // Only a title, which the title row shows, so the list starts at the top
    // of the page; rescanning is the list's last row.
    final header = FrostPageHeader(
      title: FrostText(t.engines.title(count: list.length)),
    );
    if (engines case AsyncError(:final error) when list.isEmpty) {
      return FrostPinnedChrome(
        chrome: header,
        body: FrostErrorContent(
          message: t.engines.listFailed(error: errorText(error)),
          onRetry: _rescan,
        ),
      );
    }
    if (engines is AsyncLoading && list.isEmpty) {
      return FrostPinnedChrome(
        chrome: header,
        body: Center(
          child: FrostActivityIndicator(semanticLabel: t.engines.reading),
        ),
      );
    }
    if (list.isEmpty) {
      return FrostPinnedChrome(
        chrome: header,
        body: FrostEmptyState(
          icon: AppIcons.engines,
          title: t.engines.noneFound,
          message: t.engines.noneFoundHint,
          actionLabel: t.common.rescan,
          onAction: _rescan,
        ),
      );
    }

    final selectedId = ref.watch(engineSelectionProvider);
    final selected = list.where((e) => e.id == selectedId).firstOrNull;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < FrostSizeClass.medium.minimumWidth;
        // Why is technical, and in the log.
        return NoticeHost(
          id: problems.isEmpty ? null : problems.join('\n'),
          notice: FrostInlineBanner(
            tone: FrostBannerTone.caution,
            title: t.engines.scanProblems(n: problems.length),
            message: t.engines.scanProblemsHint,
          ),
          child: FrostSplitView(
            initialPrimaryWidth:
                ref.read(enginesListWidthProvider) ?? _defaultListWidth,
            onPrimaryWidthChanged: ref
                .read(enginesListWidthProvider.notifier)
                .set,
            header: header,
            primary: _EngineList(
              engines: list,
              onRescan: _rescan,
              selectedId: selected?.id,
              onSelected: (id) {
                unawaited(
                  ref.read(engineSelectionProvider.notifier).select(id),
                );
                setState(() => _open = true);
              },
            ),
            secondary: selected == null
                ? (compact
                      ? null
                      : FrostEmptyState(
                          icon: AppIcons.engines,
                          title: t.engines.select,
                        ))
                : compact && !_open
                ? null
                : _EngineDetail(key: ValueKey(selected.id), engine: selected),
            onCloseSecondary: () => setState(() => _open = false),
          ),
        );
      },
    );
  }
}

class _EngineList extends ConsumerWidget {
  const _EngineList({
    required this.engines,
    required this.onRescan,
    required this.selectedId,
    required this.onSelected,
  });

  final List<EngineManifest> engines;
  final VoidCallback onRescan;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final states = ref.watch(engineStatesProvider);
    return CustomScrollView(
      slivers: [
        const FrostChromeSpacer(),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: FrostGap.section),
          sliver: SliverList.list(
            children: [
              for (final engine in engines)
                FrostNavigationColumnRow(
                  leading: FrostLeading.custom(
                    FrostAvatar.person(
                      name: engine.name,
                      size: FrostAvatarSize.small,
                    ),
                  ),
                  title: engine.name,
                  contentTitle: true,
                  subtitle: FrostRowSubtitle(
                    engine.description?.text ?? engine.id,
                    content: true,
                    maxLines: 2,
                  ),
                  trailing: FrostStatusDot(
                    tone: statusTone(engineStatus(states[engine.id]).tone),
                    label: null,
                  ),
                  selected: engine.id == selectedId,
                  onPressed: () => onSelected(engine.id),
                ),
              FrostNavigationColumnRow(
                leading: FrostGlyph.icon(FrostIconSet.of(context).refresh),
                title: t.common.rescan,
                onPressed: onRescan,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EngineDetail extends ConsumerStatefulWidget {
  const _EngineDetail({required this.engine, super.key});

  final EngineManifest engine;

  @override
  ConsumerState<_EngineDetail> createState() => _EngineDetailState();
}

class _EngineDetailState extends ConsumerState<_EngineDetail> {
  EngineConfig? _pending;
  Timer? _saveTimer;
  late final Settings _settings = ref.read(settingsProvider.notifier);

  EngineManifest get engine => widget.engine;

  @override
  void initState() {
    super.initState();
    _settings; // Bind while ref is usable; dispose must not read providers.
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    final pending = _pending;
    if (pending != null) {
      final id = engine.id;
      unawaited(
        _settings.update((s) => s.withEngine(id, pending)).catchError((_) {}),
      );
    }
    super.dispose();
  }

  EngineConfig _config() =>
      _pending ?? ref.read(settingsProvider).engine(engine.id);

  /// Edits apply immediately in the form and are written shortly after
  /// typing stops.
  void _edit(EngineConfig next) {
    setState(() => _pending = next);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _flush);
  }

  Future<void> _flush() async {
    final pending = _pending;
    if (pending == null) return;
    try {
      await _settings.update((s) => s.withEngine(engine.id, pending));
      if (mounted && identical(_pending, pending)) {
        setState(() => _pending = null);
      }
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final config = _config();
    final snapshot = ref.watch(engineStateProvider(engine.id));
    final running = isRunning(snapshot);
    final description = ref.watch(engineDescriptionProvider(engine.id));

    final managed = config.mode == EngineMode.managed;
    final specs = managed ? engine.settings : const <ParamSpec>[];
    ParamForm form({required bool advanced}) => ParamForm(
      specs: [
        for (final spec in specs)
          if (spec.advanced == advanced) spec,
      ],
      groups: engine.settingGroups,
      values: withDefaults(engine.settings, config.settings),
      foldAdvanced: false,
      onChanged: (key, value) =>
          _edit(config.copyWith(settings: {...config.settings, key: value})),
    );
    final startup = SectionCard(
      title: t.engines.launchSettings,
      footnote: running ? t.engines.restartToApply : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (specs.any((spec) => !spec.advanced)) ...[
            form(advanced: false),
            const SizedBox(height: FrostGap.group),
          ],
          _StartFields(config: config, onEdit: _edit),
        ],
      ),
    );
    final advanced = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ModeSection(
          engine: engine,
          config: config,
          running: running,
          onEdit: _edit,
          settings: specs.any((spec) => spec.advanced)
              ? form(advanced: true)
              : null,
        ),
        const SizedBox(height: FrostGap.section),
        SectionCard(
          title: t.engines.runtimeInfo,
          child: FrostSelectionArea(
            child: FrostKeyValueList(
              entries: [
                FrostKeyValue(
                  label: t.common.address,
                  value: snapshot?.baseUrl ?? '—',
                ),
                FrostKeyValue(
                  label: t.engines.process,
                  value: snapshot?.processId?.toString() ?? '—',
                ),
                FrostKeyValue(
                  label: t.engines.weightPrecision,
                  value: switch (description?.weightPrecision) {
                    final precision? => precisionName(precision),
                    null => '—',
                  },
                ),
                FrostKeyValue.path(
                  label: t.engines.pluginFolder,
                  value: engine.directory,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: FrostGap.section),
        _EngineLog(engineId: engine.id),
      ],
    );

    final problem = snapshot?.problem;
    final failed = snapshot?.phase == EnginePhase.failed;
    return NoticeHost(
      id: problem != null
          ? (snapshot!.phase, problem.code, problem.detail)
          : failed
          ? snapshot!.message ?? ''
          : null,
      notice: problem != null
          ? EngineProblemBanner(
              engineId: engine.id,
              problem: problem,
              tone: failed ? FrostBannerTone.negative : FrostBannerTone.caution,
            )
          : failed
          ? FrostInlineBanner(
              tone: FrostBannerTone.negative,
              title: t.engines.problem.title,
              message: errorText(snapshot!.message ?? ''),
            )
          : null,
      child: CustomScrollView(
        slivers: [
          const FrostChromeSpacer(),
          FrostSliverContentColumn(
            maxWidth: FrostMetrics.readingMaxWidth,
            sliver: SliverPadding(
              padding: const EdgeInsets.only(bottom: FrostGap.section),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SubjectHeader(
                      engine: engine,
                      snapshot: snapshot,
                      onStart: () async {
                        await _flush();
                        if (context.mounted) {
                          await requestEngineStart(context, ref, engine.id);
                        }
                      },
                      onRun: _run,
                    ),
                    const SizedBox(height: FrostGap.section),
                    startup,
                    const SizedBox(height: FrostGap.section),
                    FrostDisclosure(
                      key: const ValueKey('engine-advanced'),
                      title: t.common.advanced,
                      child: Padding(
                        padding: const EdgeInsets.only(top: FrostGap.group),
                        child: advanced,
                      ),
                    ),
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

/// The engine's identity, state and its start, restart and stop actions.
class _SubjectHeader extends ConsumerWidget {
  const _SubjectHeader({
    required this.engine,
    required this.snapshot,
    required this.onStart,
    required this.onRun,
  });

  final EngineManifest engine;
  final EngineSnapshot? snapshot;
  final Future<void> Function() onStart;
  final Future<void> Function(Future<void> Function() action) onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = this.snapshot;
    final status = engineStatus(snapshot);
    final running = isRunning(snapshot);
    final states = ref.read(engineStatesProvider.notifier);
    final start = FrostButton.prominent(
      label: t.engines.start,
      icon: AppIcons.start,
      onPressed: onStart,
    );
    final restart = FrostButton.outlined(
      label: t.engines.restart,
      icon: AppIcons.restart,
      onPressed: () => onRun(() async {
        await states.stop(engine.id);
        await states.start(engine.id);
      }),
    );
    final name = FrostWrap(
      children: [
        FrostText(engine.name, role: FrostTextRole.title2, content: true),
        if (engine.version.isNotEmpty)
          FrostText(
            'v${engine.version}',
            role: FrostTextRole.footnote,
            tone: FrostTextTone.tertiary,
          ),
        if (engine.homepage case final homepage?)
          FrostButton.icon(
            icon: FrostIconSet.of(context).externalLink,
            label: t.engines.homepage,
            tooltip: homepage,
            size: FrostControlSize.compact,
            onPressed: () => openInBrowser(homepage),
          ),
      ],
    );
    final buttons = [
      // Start and restart take turns in one place.
      Steady(
        alignment: AlignmentDirectional.centerEnd,
        reserve: [start, restart],
        child: running ? restart : start,
      ),
      const SizedBox(width: FrostGap.related),
      FrostButton.outlined(
        label: t.engines.stop,
        icon: AppIcons.stop,
        role: FrostButtonRole.destructive,
        onPressed: !running || snapshot?.phase == EnginePhase.stopping
            ? null
            : () => onRun(() => states.stop(engine.id)),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) =>
              box.maxWidth < MediaQuery.textScalerOf(context).scale(480)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    name,
                    const SizedBox(height: FrostGap.related),
                    FrostWrap(children: buttons),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: FrostGap.group),
                    ...buttons,
                  ],
                ),
        ),
        const SizedBox(height: FrostGap.related),
        Row(
          children: [
            Steady(
              reserve: [
                for (final label in [
                  t.engines.notStarted,
                  t.engines.starting,
                  t.engines.generating,
                  t.engines.ready,
                  t.engines.stopping,
                  t.common.failed,
                ])
                  FrostBadge(label: label),
              ],
              child: FrostBadge(
                label: status.label,
                tone: badgeTone(status.tone),
              ),
            ),
            const SizedBox(width: FrostGap.group),
            if (snapshot?.phase == EnginePhase.starting)
              Expanded(
                child: FrostTooltip(
                  message: t.synthesis.firstLoad,
                  child: ElapsedText(
                    text: (time) => t.synthesis.loadingModel(time: time),
                  ),
                ),
              ),
          ],
        ),
        if (engine.description case final description?) ...[
          const SizedBox(height: FrostGap.related),
          FrostText(
            description.text,
            tone: FrostTextTone.secondary,
            content: true,
          ),
        ],
      ],
    );
  }
}

/// How Studio reaches the engine, as its own process or an external service,
/// and the settings few users need.
class _ModeSection extends StatelessWidget {
  const _ModeSection({
    required this.engine,
    required this.config,
    required this.running,
    required this.onEdit,
    this.settings,
  });

  final EngineManifest engine;
  final EngineConfig config;
  final bool running;
  final ValueChanged<EngineConfig> onEdit;
  final Widget? settings;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: t.engines.runMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ParamField(
            spec: EnumParam({
              'key': 'mode',
              'label': t.engines.mode,
              'options': [
                {'value': 'managed', 'label': t.engines.managed},
                {'value': 'external', 'label': t.engines.external},
              ],
              'comment': config.mode == EngineMode.managed
                  ? t.engines.managedHint
                  : t.engines.externalHint,
            }),
            value: config.mode.name,
            enabled: !running && engine.managed,
            onChanged: (v) =>
                onEdit(config.copyWith(mode: EngineMode.parse(v))),
          ),
          if (config.mode == EngineMode.external) ...[
            const SizedBox(height: FrostGap.group),
            ParamField(
              spec: StringParam({
                'key': 'url',
                'label': t.engines.serviceUrl,
                'placeholder': 'http://127.0.0.1:8000',
              }),
              value: config.url,
              enabled: !running,
              onChanged: (v) =>
                  onEdit(config.copyWith(url: v as String? ?? '')),
            ),
          ],
          if (settings case final settings?) ...[
            const SizedBox(height: FrostGap.group),
            settings,
          ],
        ],
      ),
    );
  }
}

/// When the engine starts by itself.
class _StartFields extends StatelessWidget {
  const _StartFields({required this.config, required this.onEdit});

  final EngineConfig config;
  final ValueChanged<EngineConfig> onEdit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ParamField(
        spec: BoolParam({'key': 'auto_start', 'label': t.engines.autoStart}),
        value: config.autoStart,
        onChanged: (v) => onEdit(config.copyWith(autoStart: v == true)),
      ),
      const SizedBox(height: FrostGap.group),
      ParamField(
        spec: BoolParam({
          'key': 'start_on_demand',
          'label': t.engines.onDemand,
          'comment': t.engines.onDemandHint,
        }),
        value: config.startOnDemand,
        onChanged: (v) => onEdit(config.copyWith(startOnDemand: v == true)),
      ),
    ],
  );
}

/// This engine's lines of the log journal.
class _EngineLog extends ConsumerWidget {
  const _EngineLog({required this.engineId});

  final String engineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref
        .watch(logsProvider)
        .where((l) => l.source == engineId)
        .toList();
    return SectionCard(
      title: t.engines.log,
      trailing: [
        FrostButton.icon(
          icon: FrostIconSet.of(context).copy,
          label: t.common.copyAll,
          size: FrostControlSize.compact,
          onPressed: lines.isEmpty ? null : () => copyLogLines(lines),
        ),
      ],
      child: LogBox(
        height: LogBox.sectionHeight,
        child: lines.isEmpty
            ? Center(
                child: FrostText(
                  t.common.noLogs,
                  role: FrostTextRole.footnote,
                  tone: FrostTextTone.tertiary,
                ),
              )
            : LogLines(lines: lines, showSource: false),
      ),
    );
  }
}
