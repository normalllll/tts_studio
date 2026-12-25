import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/jianying/logic.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/settings/gateway_problem.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/jianying.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/ui/custom/setup_steps.dart';

const _columnMaxWidth = 1000.0;

/// Sections sit side by side from this content width.
const _besideMinWidth = 720.0;
const _engineColumnWidth = 280.0;

Future<void> _act(Future<void> Function() action) async {
  try {
    await action();
  } catch (error) {
    FrostToast.error(errorText(error));
  }
}

/// Whether Jianying is wired to the local engine: the gateway, the injection
/// into Jianying, and the settings of the dubbing. Built only while shown, since
/// the injector state is polled.
class JianyingPage extends ConsumerWidget {
  const JianyingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gateway = ref.watch(gatewayProvider);
    final injector = ref.watch(injectorProvider);
    final settings = ref.watch(settingsProvider);
    final engineId = settings.jianyingEngine;
    final engineSnapshot = engineId == null
        ? null
        : ref.watch(engineStateProvider(engineId));

    final steps = [
      SetupStep(
        label: t.jianying.stepGateway,
        done: gateway.phase == GatewayPhase.running,
      ),
      SetupStep(
        label: t.jianying.stepEngine,
        done: engineSnapshot?.phase == EnginePhase.ready,
      ),
      SetupStep(
        label: t.jianying.stepInjected,
        done: injector.value?.phase == InjectorPhase.online,
      ),
    ];
    final injection = injector.value?.error ?? injector.error;
    final failed = gateway.phase == GatewayPhase.failed;

    return NoticeHost(
      id: failed || injection != null
          ? '${gateway.problem?.code} ${gateway.error} $injection'
          : null,
      notice: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FrostGap.group,
        children: [
          if (failed) GatewayProblemBanner(status: gateway),
          if (injection != null)
            FrostInlineBanner(
              tone: FrostBannerTone.negative,
              message: _injectionFailure(injection),
            ),
        ],
      ),
      child: FrostPinnedChrome(
        chrome: FrostPageHeader(title: FrostText(t.jianying.title)),
        // The capped column starts at the content edge like the other pages
        // rather than floating centred in a wide window.
        body: FrostColumnPlacement(
          alignment: FrostColumnAlignment.start,
          child: CustomScrollView(
            slivers: [
              const FrostChromeSpacer(),
              FrostSliverContentColumn(
                maxWidth: _columnMaxWidth,
                sliver: SliverPadding(
                  padding: const EdgeInsets.only(bottom: FrostGap.section),
                  sliver: SliverToBoxAdapter(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Larger text needs proportionally wider columns.
                        final beside =
                            constraints.maxWidth >=
                            MediaQuery.textScalerOf(context)
                                .scale(_besideMinWidth);
                        final gatewayCard = _GatewaySection(status: gateway);
                        final injectorCard = _InjectorSection(
                          status: injector,
                          gateway: gateway,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FrostText(
                              t.jianying.intro,
                              tone: FrostTextTone.secondary,
                            ),
                            const SizedBox(height: FrostGap.section),
                            SetupSteps(steps: steps),
                            const SizedBox(height: FrostGap.section),
                            if (beside)
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(child: gatewayCard),
                                    const SizedBox(width: FrostGap.section),
                                    Expanded(child: injectorCard),
                                  ],
                                ),
                              )
                            else ...[
                              gatewayCard,
                              const SizedBox(height: FrostGap.section),
                              injectorCard,
                            ],
                            const SizedBox(height: FrostGap.section),
                            _DubbingSettings(beside: beside),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cause is program output: it goes to the log.
String _injectionFailure(Object cause) {
  logFailure(cause.toString());
  return t.jianying.failed;
}

/// A status section body: details, and the action at the end.
class _StatusBody extends StatelessWidget {
  const _StatusBody({required this.details, required this.action});

  final List<FrostKeyValue> details;
  final Widget action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FrostSelectionArea(child: FrostKeyValueList(entries: details)),
      const SizedBox(height: FrostGap.group),
      Align(alignment: AlignmentDirectional.centerEnd, child: action),
    ],
  );
}

class _GatewaySection extends ConsumerWidget {
  const _GatewaySection({required this.status});

  final GatewayStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = status.phase == GatewayPhase.running;
    final settings = ref.watch(settingsProvider);
    final gateway = ref.read(gatewayProvider.notifier);
    final stop = FrostButton.outlined(
      label: t.jianying.stopGateway,
      onPressed: () => _act(gateway.stop),
    );
    final start = FrostButton.prominent(
      label: t.jianying.startGateway,
      onPressed: () => _act(gateway.start),
    );
    return SectionCard(
      title: t.app.gateway,
      trailing: [
        FrostBadge(
          label: switch (status.phase) {
            GatewayPhase.running => t.common.running,
            GatewayPhase.failed => t.common.failed,
            GatewayPhase.stopped => t.common.stopped,
          },
          tone: switch (status.phase) {
            GatewayPhase.running => FrostBadgeTone.positive,
            GatewayPhase.failed => FrostBadgeTone.negative,
            GatewayPhase.stopped => FrostBadgeTone.neutral,
          },
        ),
      ],
      child: _StatusBody(
        details: [
          FrostKeyValue(
            label: t.common.address,
            value:
                status.url ??
                'http://${settings.gatewayHost}:${settings.gatewayPort}',
          ),
          FrostKeyValue(
            label: t.jianying.interface,
            value: '/tts · /jianying/*',
          ),
        ],
        action: Steady(
          alignment: AlignmentDirectional.centerEnd,
          reserve: [start, stop],
          child: running ? stop : start,
        ),
      ),
    );
  }
}

class _InjectorSection extends ConsumerWidget {
  const _InjectorSection({required this.status, required this.gateway});

  final AsyncValue<InjectorStatus> status;
  final GatewayStatus gateway;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = status.value;
    final phase = value?.phase ?? InjectorPhase.offline;
    final (tone, label) = switch (phase) {
      InjectorPhase.online => (FrostBadgeTone.positive, t.jianying.injected),
      InjectorPhase.starting => (FrostBadgeTone.accent, t.jianying.injecting),
      InjectorPhase.failed => (FrostBadgeTone.negative, t.common.failed),
      InjectorPhase.unresponsive => (
        FrostBadgeTone.caution,
        t.jianying.unresponsive,
      ),
      InjectorPhase.offline => (FrostBadgeTone.neutral, t.jianying.offline),
    };
    final inject = phase == InjectorPhase.online
        ? t.jianying.reinject
        : t.jianying.inject;
    final canInject =
        value?.available == true && gateway.phase == GatewayPhase.running;
    return SectionCard(
      title: t.jianying.injection,
      trailing: [FrostBadge(label: label, tone: tone)],
      child: _StatusBody(
        details: [
          FrostKeyValue(
            label: t.jianying.process,
            value: value == null || value.processId == 0
                ? '—'
                : '${value.processId}',
          ),
          FrostKeyValue(
            label: t.jianying.port,
            value: value == null || value.port == 0 ? '—' : '${value.port}',
          ),
        ],
        action: FrostButton.prominent(
          label: inject,
          labelWidget: SteadyLabel(
            inject,
            others: [t.jianying.inject, t.jianying.reinject],
          ),
          onPressed: canInject
              ? () => _act(ref.read(injectorProvider.notifier).inject)
              : null,
        ),
      ),
    );
  }
}

class _DubbingSettings extends ConsumerStatefulWidget {
  const _DubbingSettings({required this.beside});

  /// Whether the engine column sits beside the parameters.
  final bool beside;

  @override
  ConsumerState<_DubbingSettings> createState() => _DubbingSettingsState();
}

class _DubbingSettingsState extends ConsumerState<_DubbingSettings> {
  Json? _pending;
  Timer? _timer;
  late final Settings _settings;

  @override
  void initState() {
    super.initState();
    _settings = ref.read(settingsProvider.notifier);
    unawaited(_act(_settings.reload));
  }

  @override
  void dispose() {
    _timer?.cancel();
    final pending = _pending;
    if (pending != null) {
      // Riverpod cannot notify listeners while Flutter is unmounting the page.
      unawaited(Future<void>.microtask(() => _persistParams(pending)));
    }
    super.dispose();
  }

  /// Replaces all parameters with [next] and says so, with a way back to
  /// [before] while the page is open.
  void _replace(Json next, Json before, String message) {
    _edit(next);
    FrostToast.success(
      message,
      actionLabel: t.common.undo,
      onAction: () {
        if (mounted) _edit(before);
      },
    );
  }

  void _edit(Json params) {
    setState(() => _pending = params);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 600), _flush);
  }

  Future<void> _flush() async {
    final pending = _pending;
    if (pending == null) return;
    setState(() => _pending = null);
    await _persistParams(pending);
  }

  Future<void> _persistParams(Json params) =>
      _save((s) => s.withJianying(params: params));

  Widget get _engineNote => FrostText(
    t.jianying.engineRequired,
    role: FrostTextRole.footnote,
    tone: FrostTextTone.caution,
  );

  Future<void> _save(StudioSettings Function(StudioSettings) change) =>
      _act(() => _settings.update(change));

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final engines =
        ref.watch(installedEnginesProvider).value ?? const <EngineManifest>[];
    final states = ref.watch(engineStatesProvider);
    final engineId = settings.jianyingEngine;
    final description = engineId == null
        ? null
        : ref.watch(engineFormProvider(engineId));
    // The fields show before the engine runs, but only it takes changes.
    final ready =
        engineId != null &&
        ref.watch(engineDescriptionProvider(engineId)) != null;
    final running = isRunning(states[engineId]);
    final params = _pending ?? settings.jianyingParams;

    final engineColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostPicker<String>.menu(
          label: t.jianying.dubbingEngine,
          value: engineId,
          options: [
            for (final engine in engines)
              FrostPickerOption(
                value: engine.id,
                label: engine.name,
                subtitle: engineStatus(states[engine.id]).label,
              ),
          ],
          onChanged: (id) {
            if (id == engineId) return;
            _timer?.cancel();
            _pending = null;
            _save(
              (s) =>
                  s.withJianying(engine: id, params: const <String, Object?>{}),
            );
          },
        ),
        const SizedBox(height: FrostGap.group),
        ParamField(
          spec: BoolParam({
            'key': 'save_history',
            'label': t.jianying.saveHistory,
          }),
          value: settings.jianyingSaveHistory,
          onChanged: (v) =>
              _save((s) => s.withJianying(saveHistory: v == true)),
        ),
        const SizedBox(height: FrostGap.group),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FrostButton.outlined(
            label: t.common.startEngine,
            onPressed: engineId == null || running
                ? null
                : () => requestEngineStart(context, ref, engineId),
          ),
        ),
        const SizedBox(height: FrostGap.related),
        Steady(
          reserve: [_engineNote],
          child: engineId == null || ready ? null : _engineNote,
        ),
      ],
    );

    final Widget parameters = engineId == null
        ? FrostText(
            t.jianying.chooseEngine,
            role: FrostTextRole.footnote,
            tone: FrostTextTone.secondary,
          )
        : description == null
        ? const SizedBox.shrink()
        : ParamForm(
            specs: description.params,
            groups: description.groups,
            values: withDefaults(description.params, params),
            enabled: ready,
            onChanged: (key, value) => _edit({...params, key: value}),
          );

    return SectionCard(
      title: t.jianying.dubbingSettings,
      trailing: [
        FrostButton.plain(
          label: t.jianying.useDraft,
          size: FrostControlSize.compact,
          onPressed: !ready
              ? null
              : () {
                  final draft = ref.read(draftProvider);
                  if (draft.engineId != engineId) {
                    FrostToast.warning(t.jianying.draftMismatch);
                    return;
                  }
                  _replace(
                    draft.paramsFor(engineId),
                    params,
                    t.jianying.draftApplied,
                  );
                },
        ),
        FrostButton.plain(
          label: t.common.restoreDefault,
          size: FrostControlSize.compact,
          onPressed: !ready
              ? null
              : () => _replace(const {}, params, t.jianying.defaultsApplied),
        ),
      ],
      child: widget.beside
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: _engineColumnWidth, child: engineColumn),
                const SizedBox(width: FrostGap.section),
                Expanded(child: parameters),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                engineColumn,
                const SizedBox(height: FrostGap.section),
                parameters,
              ],
            ),
    );
  }
}
