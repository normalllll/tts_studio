import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/tile.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/models.dart' as core;
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// Sets the model of an engine and says when the change takes effect. Returns
/// whether it was set.
Future<bool> useModel(
  WidgetRef ref,
  core.EngineModel engine,
  String path,
  String name,
) async {
  try {
    final running = isRunning(ref.read(engineStatesProvider)[engine.engineId]);
    await ref
        .read(engineModelsProvider.notifier)
        .use(engine.engineId, engine.setting, path);
    FrostToast.success(
      running ? t.models.usedRestart(name: name) : t.models.used(name: name),
    );
    return true;
  } catch (error) {
    FrostToast.error(errorText(error));
    return false;
  }
}

/// Lets the user pick a GGUF file for an engine and checks it first. Returns
/// whether the engine now uses it.
Future<bool> chooseModelFile(WidgetRef ref, core.EngineModel engine) async {
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: t.models.existing,
      type: FileType.custom,
      allowedExtensions: const ['gguf'],
    );
    final path = file?.path;
    if (path == null) return false;
    await core.checkModelFile(engineId: engine.engineId, path: path);
    return await useModel(ref, engine, path, p.basename(path));
  } catch (error) {
    FrostToast.error(errorText(error));
    return false;
  }
}

/// The base models per engine: download, installation and the one in use.
class ModelsPage extends ConsumerWidget {
  const ModelsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final models = ref.watch(modelsProvider);
    final entries = models.value;
    final engines = ref.watch(engineModelsProvider).value ?? const [];
    final source = ref.watch(settingsProvider.select((s) => s.modelSource));

    Future<void> setSource(String id) async {
      try {
        await ref
            .read(settingsProvider.notifier)
            .update((s) => s.withModelSource(id));
      } catch (error) {
        FrostToast.error(errorText(error));
      }
    }

    final header = FrostPageHeader(
      title: FrostText(t.models.title),
      controls: [
        FrostToolbarItem.menu(
          label: t.models.source,
          valueLabel:
              '${t.models.source} · ${source.isEmpty ? t.models.sourceAuto : sourceName(source)}',
          priority: FrostToolbarPriority.high,
          entries: [
            FrostMenuAction(
              t.models.sourceAuto,
              detail: t.models.sourceAutoHint,
              checked: source.isEmpty,
              onSelected: () => setSource(''),
            ),
            for (final option in core.downloadSources())
              FrostMenuAction(
                localized(option.nameJson),
                checked: source == option.id,
                onSelected: () => setSource(option.id),
              ),
          ],
        ),
      ],
    );

    final Widget body = switch (models) {
      AsyncError(:final error) when entries == null => FrostErrorContent(
        message: t.models.readFailed(error: errorText(error)),
        onRetry: () => ref.invalidate(modelsProvider),
      ),
      _ when entries == null => Center(
        child: FrostActivityIndicator(semanticLabel: t.models.reading),
      ),
      _ => CustomScrollView(
        slivers: [
          const FrostChromeSpacer(),
          FrostSliverContentColumn(
            maxWidth: FrostMetrics.readingMaxWidth,
            sliver: SliverPadding(
              padding: const EdgeInsets.only(bottom: FrostGap.section),
              sliver: SliverList.list(
                children: [
                  FrostText(t.models.subtitle, tone: FrostTextTone.secondary),
                  for (final engineId in {for (final m in entries) m.engineId})
                    Padding(
                      padding: const EdgeInsets.only(top: FrostGap.section),
                      child: _EngineSection(
                        engineId: engineId,
                        models: [
                          for (final model in entries)
                            if (model.engineId == engineId) model,
                        ],
                        current: engines
                            .where((e) => e.engineId == engineId)
                            .firstOrNull,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    };
    return FrostPinnedChrome(chrome: header, body: body);
  }
}

class _EngineSection extends ConsumerWidget {
  const _EngineSection({
    required this.engineId,
    required this.models,
    required this.current,
  });

  final String engineId;
  final List<core.ModelEntry> models;

  /// Null when the engine is not installed.
  final core.EngineModel? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = this.current;
    final manifest = ref.watch(engineManifestProvider(engineId));
    // The catalog's own files have rows; another file shows where it is.
    final other =
        current != null && !models.any((m) => p.equals(m.path, current.path));
    return FrostGroupedSection(
      header: manifest?.name ?? models.first.name,
      children: [
        for (final model in models)
          ModelTile(
            key: ValueKey(model.id),
            model: model,
            inUse:
                current != null &&
                current.problem == null &&
                p.equals(current.path, model.path),
            onUse: current == null
                ? null
                : () => useModel(ref, current, model.path, model.name),
          ),
        if (current != null)
          FrostListRow(
            title: t.models.existing,
            subtitle: FrostRowSubtitle(
              !other
                  ? t.models.existingHint
                  : current.problem == null
                  ? t.models.current(path: current.path)
                  : problemText(current.problem!),
              tone: other && current.problem != null
                  ? FrostTextTone.negative
                  : FrostTextTone.secondary,
            ),
            trailing: FrostButton.outlined(
              label: t.models.chooseFile,
              onPressed: () => chooseModelFile(ref, current),
            ),
          ),
      ],
    );
  }
}
