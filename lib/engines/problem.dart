import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/links.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/start.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/page.dart' show chooseModelFile;
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';

const _precisionKeys = ['weight_precision', 'compute_precision', 'tf32'];

/// Why an engine cannot start or speak, with the ways out as buttons.
class EngineProblemBanner extends ConsumerWidget {
  const EngineProblemBanner({
    required this.engineId,
    required this.problem,
    this.tone = FrostBannerTone.negative,
    this.title,
    this.onRetry,
    this.onDismiss,
    super.key,
  });

  final String engineId;
  final Problem problem;
  final FrostBannerTone tone;
  final String? title;

  /// What failed, done again; null starts or restarts the engine.
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  Future<void> _restart(BuildContext context, WidgetRef ref) async {
    final states = ref.read(engineStatesProvider);
    if (isRunning(states[engineId])) {
      await ref.read(engineStatesProvider.notifier).stop(engineId);
    }
    if (context.mounted) await requestEngineStart(context, ref, engineId);
  }

  /// Changes launch settings and starts the engine with them.
  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    Json Function(Json) change,
  ) async {
    try {
      await ref.read(settingsProvider.notifier).update((settings) {
        final config = settings.engine(engineId);
        return settings.withEngine(
          engineId,
          config.copyWith(settings: change(config.settings)),
        );
      });
      if (context.mounted) await _restart(context, ref);
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  /// Installs the model the engine is set to, or shows the ones there are.
  Future<void> _download(WidgetRef ref) async {
    ref.read(destinationProvider.notifier).go(Destination.models);
    try {
      final models = await ref.read(modelsProvider.future);
      final model = models
          .where(
            (m) =>
                m.engineId == engineId &&
                p.equals(m.path, problem.detail) &&
                (m.phase == ModelPhase.notInstalled ||
                    m.phase == ModelPhase.paused),
          )
          .firstOrNull;
      if (model != null) {
        await ref.read(modelsProvider.notifier).install(model.id);
      }
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref) {
    final l = t.engines.problem;
    final manifest = ref.watch(engineManifestProvider(engineId));
    final settings = ref.watch(
      settingsProvider.select((s) => s.engine(engineId).settings),
    );
    final values = withDefaults(manifest?.settings ?? const [], settings);
    // Whether the engine has a setting with this choice, not yet chosen.
    bool offers(String key, String choice) =>
        values[key] != choice &&
        (manifest?.settings ?? const <ParamSpec>[])
            .whereType<EnumParam>()
            .where((spec) => spec.key == key)
            .any((spec) => spec.options.any((o) => o.value == choice));

    FrostButton action(String label, VoidCallback run) =>
        FrostButton.tinted(label: label, onPressed: run);
    final retry = FrostButton.outlined(
      label: onRetry == null ? l.startAgain : t.frost.retry,
      onPressed: onRetry ?? () => unawaited(_restart(context, ref)),
    );
    final models = FrostButton.outlined(
      label: l.openModels,
      onPressed: () =>
          ref.read(destinationProvider.notifier).go(Destination.models),
    );
    switch (problem.code) {
      case ProblemCode.modelNotInstalled:
        final engine = ref
            .watch(engineModelsProvider)
            .value
            ?.where((model) => model.engineId == engineId)
            .firstOrNull;
        if (engine == null) return [retry];
        return [
          action(l.download, () => unawaited(_download(ref))),
          FrostButton.outlined(
            label: l.chooseFile,
            onPressed: () async {
              if (await chooseModelFile(ref, engine) && context.mounted) {
                await _restart(context, ref);
              }
            },
          ),
        ];
      case ProblemCode.outOfMemory:
        return [
          if (offers('weight_precision', 'q8_0'))
            action(
              l.smallerPrecision,
              () => _change(
                context,
                ref,
                (values) => {...values, 'weight_precision': 'q8_0'},
              ),
            )
          else if (offers('device', 'cpu'))
            action(
              l.useCpu,
              () => _change(
                context,
                ref,
                (values) => {...values, 'device': 'cpu'},
              ),
            ),
          retry,
        ];
      case ProblemCode.driverMissing ||
          ProblemCode.driverOutdated ||
          ProblemCode.gpuUnusable:
        return [
          action(l.openDrivers, () => openInBrowser(driverDownloads)),
          retry,
        ];
      case ProblemCode.gpuUnavailable:
        return [
          if (offers('device', 'auto'))
            action(
              l.autoDevice,
              () => _change(
                context,
                ref,
                (values) => {...values}..remove('device'),
              ),
            ),
          retry,
        ];
      case ProblemCode.precisionUnsupported:
        return [
          action(
            l.defaultPrecision,
            () => _change(
              context,
              ref,
              (values) =>
                  {...values}
                    ..removeWhere((key, _) => _precisionKeys.contains(key)),
            ),
          ),
        ];
      case ProblemCode.gpuUnsupported:
        return [
          if (offers('device', 'cpu'))
            action(
              l.useCpu,
              () => _change(
                context,
                ref,
                (values) => {...values, 'device': 'cpu'},
              ),
            ),
        ];
      case ProblemCode.engineSdkMissing:
        return [
          action(
            l.openEngineFolder,
            () => unawaited(openInExplorer(problem.detail)),
          ),
          retry,
        ];
      case ProblemCode.engineMissing ||
          ProblemCode.engineLibraryMissing ||
          ProblemCode.engineLibraryMismatch ||
          ProblemCode.cudaLibraryMissing ||
          ProblemCode.cudaLibraryMismatch:
        return [
          retry,
          FrostButton.outlined(
            label: l.openFolder,
            onPressed: () => unawaited(
              openInExplorer(ref.read(startupProvider).requireValue.studioDir),
            ),
          ),
        ];
      case ProblemCode.baseModelMismatch ||
          ProblemCode.notFound ||
          ProblemCode.notAModel ||
          ProblemCode.foreignModel ||
          ProblemCode.incompleteModel ||
          ProblemCode.damagedFile ||
          ProblemCode.wrongEngine ||
          ProblemCode.unusableVariant:
        return [models];
      default:
        return [retry];
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Installed since: the engine only has to be started.
    final installed =
        problem.code == ProblemCode.modelNotInstalled &&
        ref
                .watch(engineModelsProvider)
                .value
                ?.any((m) => m.engineId == engineId && m.problem == null) ==
            true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostInlineBanner(
          tone: installed ? FrostBannerTone.positive : tone,
          title: installed ? null : title,
          message: installed
              ? t.engines.problem.modelReady
              : problemText(problem),
          onDismiss: onDismiss,
        ),
        const SizedBox(height: FrostGap.related),
        FrostWrap(
          children: installed
              ? [
                  FrostButton.tinted(
                    label: t.engines.start,
                    onPressed: () => _restart(context, ref),
                  ),
                ]
              : _actions(context, ref),
        ),
      ],
    );
  }
}
