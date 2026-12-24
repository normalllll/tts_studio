import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart' show assetLanguages;
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/models.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';

/// Below this width per unit of text scale the actions go under the text.
const _actionsBesideMinWidth = 520.0;

/// One base model: what it is for, its size, and its installation.
class ModelTile extends ConsumerWidget {
  const ModelTile({
    required this.model,
    this.inUse = false,
    this.replaced = false,
    this.onUse,
    super.key,
  });

  final core.ModelEntry model;
  final bool inUse;

  /// Whether the engine uses a file the user chose instead of a download.
  final bool replaced;

  /// Makes the engine use the installed model; null hides the choice.
  final VoidCallback? onUse;

  bool get _active => switch (model.phase) {
    core.ModelPhase.queued ||
    core.ModelPhase.downloading ||
    core.ModelPhase.verifying ||
    core.ModelPhase.converting ||
    core.ModelPhase.checking => true,
    _ => false,
  };

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    if (model.done > BigInt.zero) {
      final confirmed = await showFrostConfirm(
        context: context,
        title: t.models.cancelTitle,
        message: t.models.cancelMessage(
          size: sizeText(
            model.phase == core.ModelPhase.downloading ||
                    model.phase == core.ModelPhase.paused
                ? model.done
                : model.downloadBytes,
          ),
        ),
        confirmLabel: t.models.cancel,
        cancelLabel: t.models.keepInstalling,
      );
      if (!confirmed) return;
    }
    await _run(() => ref.read(modelsProvider.notifier).cancel(model.id));
  }

  /// The current step in words, with speed and time left while downloading.
  String _status() {
    final done = sizeText(model.done), total = sizeText(model.total);
    switch (model.phase) {
      case core.ModelPhase.queued:
        return t.models.queued;
      case core.ModelPhase.verifying:
        return t.models.verifying;
      case core.ModelPhase.converting:
        return t.models.converting;
      case core.ModelPhase.checking:
        return t.models.checking;
      case core.ModelPhase.paused:
        return t.models.paused(done: done, total: total);
      case core.ModelPhase.downloading:
        final source = model.source;
        if (source == null) return t.models.connecting;
        final speed = model.bytesPerSecond;
        final left = speed > BigInt.zero
            ? ((model.total - model.done) ~/ speed).toInt()
            : null;
        return [
          t.models.downloading(
            source: sourceName(source),
            done: done,
            total: total,
          ),
          if (left != null) ...[
            t.models.speed(speed: sizeText(speed)),
            left < 60
                ? t.models.underMinute
                : t.models.minutesLeft(n: (left / 60).ceil()),
          ],
        ].join(' · ');
      case core.ModelPhase.notInstalled ||
          core.ModelPhase.installed ||
          core.ModelPhase.damaged:
        return '';
    }
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref) {
    final models = ref.read(modelsProvider.notifier);
    final cancel = FrostButton.plain(
      label: t.models.cancel,
      onPressed: () => _cancel(context, ref),
    );
    // Beside a model of the user's own, a download is only an alternative.
    FrostButton install(String label) =>
        (replaced ? FrostButton.outlined : FrostButton.tinted)(
          label: label,
          icon: FrostIconSet.of(context).download,
          onPressed: () => _run(() => models.install(model.id)),
        );
    return switch (model.phase) {
      core.ModelPhase.notInstalled => [
        install(model.problem == null ? t.models.install : t.models.retry),
      ],
      core.ModelPhase.paused => [cancel, install(t.models.resume)],
      core.ModelPhase.queued || core.ModelPhase.downloading => [
        cancel,
        FrostButton.outlined(
          label: t.models.pause,
          onPressed: () => _run(() => models.pause(model.id)),
        ),
      ],
      core.ModelPhase.verifying ||
      core.ModelPhase.converting ||
      core.ModelPhase.checking => [cancel],
      core.ModelPhase.installed => [
        if (!inUse && onUse != null)
          FrostButton.outlined(
            label: replaced ? t.models.useDownloaded : t.models.use,
            onPressed: onUse,
          ),
      ],
      core.ModelPhase.damaged => [
        FrostButton.outlined(
          label: t.models.showFile,
          onPressed: () => revealInExplorer(model.path),
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = model.phase == core.ModelPhase.installed;
    final problem = model.problem?.code == ProblemCode.cancelled
        ? null
        : model.problem;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FrostWrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FrostText(model.name, role: FrostTextRole.rowTitle),
            if (inUse)
              FrostBadge(label: t.models.inUse, tone: FrostBadgeTone.positive)
            else if (installed)
              FrostBadge(label: t.models.ready),
          ],
        ),
        const SizedBox(height: FrostGap.inline),
        FrostText(
          localized(model.descriptionJson),
          role: FrostTextRole.callout,
          tone: FrostTextTone.secondary,
        ),
        const SizedBox(height: FrostGap.inline),
        FrostText(
          [
            [for (final code in model.languages) assetLanguages[code] ?? code]
                .join(t.common.listSeparator),
            installed
                ? t.models.installedSize(size: sizeText(model.installedBytes))
                : t.models.size(
                    download: sizeText(model.downloadBytes),
                    disk: sizeText(model.diskBytes),
                  ),
          ].join(' · '),
          role: FrostTextRole.footnote,
          tone: FrostTextTone.tertiary,
        ),
      ],
    );
    final actions = _actions(context, ref);
    final status = _status();
    final total = model.total.toDouble();
    return Padding(
      padding: EdgeInsets.all(FrostGap.of(context).rowInset),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final beside =
              constraints.maxWidth >=
              MediaQuery.textScalerOf(context).scale(_actionsBesideMinWidth);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (beside)
                Row(
                  children: [
                    Expanded(child: text),
                    for (final action in actions) ...[
                      const SizedBox(width: FrostGap.related),
                      action,
                    ],
                  ],
                )
              else ...[
                text,
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: FrostGap.related),
                  FrostWrap(children: actions.reversed.toList()),
                ],
              ],
              if (status.isNotEmpty) ...[
                const SizedBox(height: FrostGap.group),
                if (model.phase != core.ModelPhase.queued) ...[
                  FrostProgressBar(
                    value: total > 0 ? model.done.toDouble() / total : 0,
                    semanticLabel: model.name,
                  ),
                  const SizedBox(height: FrostGap.inline),
                ],
                FrostText(
                  status,
                  role: FrostTextRole.footnote,
                  tone: FrostTextTone.secondary,
                  tabular: true,
                ),
              ],
              if (model.phase == core.ModelPhase.damaged) ...[
                const SizedBox(height: FrostGap.group),
                FrostInlineBanner(
                  tone: FrostBannerTone.negative,
                  title: t.models.damaged,
                  message: t.models.damagedHint,
                ),
              ] else if (problem != null && !_active) ...[
                const SizedBox(height: FrostGap.group),
                FrostInlineBanner(
                  tone: FrostBannerTone.negative,
                  message: problemText(problem),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
