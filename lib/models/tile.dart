import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/logic.dart' show assetLanguages;
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/models.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';

/// Below this width per unit of text scale the actions go under the text.
const _actionsBesideMinWidth = 520.0;

/// One base model: what it is for, its size, and its installation.
/// Its parts keep their places through every state of the installation.
class ModelTile extends ConsumerStatefulWidget {
  const ModelTile({
    required this.model,
    this.inUse = false,
    this.replaced = false,
    this.onUse,
    this.others = const [],
    this.name,
    this.onDelete,
    super.key,
  });

  final core.ModelEntry model;
  final bool inUse;

  /// Whether the engine uses a file the user chose instead of a download.
  final bool replaced;

  /// Makes the engine use the installed model; null hides the choice.
  final VoidCallback? onUse;

  /// Models shown in the same place at other times; this one keeps room for
  /// their descriptions.
  final List<core.ModelEntry> others;

  /// Its name in the interface language, where it has one.
  final String? name;

  /// Deletes an installed or damaged model from here, for one that no engine
  /// uses. Installing it again repairs it.
  final VoidCallback? onDelete;

  @override
  ConsumerState<ModelTile> createState() => _ModelTileState();
}

class _ModelTileState extends ConsumerState<ModelTile> {
  core.ModelEntry get model => widget.model;

  // The last values of the running download: an update without one of them
  // does not blank it.
  String? _source;
  BigInt? _speed;
  int? _minutes;
  BigInt _done = BigInt.zero;

  @override
  void initState() {
    super.initState();
    _remember(null);
  }

  @override
  void didUpdateWidget(ModelTile old) {
    super.didUpdateWidget(old);
    _remember(old.model);
  }

  void _remember(core.ModelEntry? before) {
    final phase = model.phase;
    if (phase != core.ModelPhase.downloading) {
      _source = _speed = _minutes = null;
      _done = model.done;
      return;
    }
    final continues =
        before != null &&
        before.id == model.id &&
        before.phase == phase &&
        before.total == model.total;
    if (!continues || model.done > _done) _done = model.done;
    _source = model.source ?? _source;
    if (model.bytesPerSecond > BigInt.zero) {
      _speed = model.bytesPerSecond;
      final seconds = (model.total - _done) ~/ model.bytesPerSecond;
      final minutes = (seconds.toInt() / 60).ceil();
      final shown = _minutes;
      // A minute more is within what the speed varies by.
      if (shown == null || minutes < shown || minutes > shown + 1) {
        _minutes = minutes;
      }
    }
  }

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

  Future<void> _cancel() async {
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

  /// The current step in words, or null when nothing is going on.
  String? get _step => switch (model.phase) {
    core.ModelPhase.queued => t.models.queued,
    core.ModelPhase.downloading =>
      _source == null
          ? t.models.connecting
          : t.models.downloading(source: sourceName(_source!)),
    core.ModelPhase.verifying => t.models.verifying,
    core.ModelPhase.converting => t.models.converting,
    core.ModelPhase.checking => t.models.checking,
    core.ModelPhase.paused => t.models.paused,
    core.ModelPhase.notInstalled ||
    core.ModelPhase.installed ||
    core.ModelPhase.damaged => null,
  };

  /// How far the step is: bytes, speed and time left, each in its own place.
  Widget _figures() {
    final (done, total) = progressSizes(_done, model.total);
    Widget cell(String? text, String widest) => Steady(
      reserve: [FigureText(widest)],
      child: text == null ? null : FigureText(text),
    );
    final speed = _speed, minutes = _minutes;
    return Row(
      children: [
        if (model.total > BigInt.zero)
          Flexible(child: FigureText('$done / $total')),
        const SizedBox(width: FrostGap.group),
        cell(
          speed == null ? null : t.models.speed(speed: speedText(speed)),
          t.models.speed(speed: '999.9 MB'),
        ),
        const SizedBox(width: FrostGap.group),
        Flexible(
          child: cell(
            minutes == null
                ? null
                : t.models.timeLeft(
                    n: padFigures(minutes < 1 ? 1 : minutes, 3),
                  ),
            t.models.timeLeft(n: '999'),
          ),
        ),
      ],
    );
  }

  List<Widget> _actions(core.ModelPhase phase, {bool failed = false}) {
    final models = ref.read(modelsProvider.notifier);
    final cancel = FrostButton.plain(
      label: t.models.cancel,
      onPressed: _cancel,
    );
    // Beside a model of the user's own, a download is only an alternative.
    FrostButton install(String label) =>
        (widget.replaced ? FrostButton.outlined : FrostButton.tinted)(
          label: label,
          icon: FrostIconSet.of(context).download,
          onPressed: () => _run(() => models.install(model.id)),
        );
    // As wide as the button that takes its place while paused.
    Widget pause(VoidCallback? onPressed) => Steady(
      alignment: AlignmentDirectional.centerEnd,
      reserve: [install(t.models.resume)],
      child: FrostButton.outlined(label: t.models.pause, onPressed: onPressed),
    );
    final delete = FrostButton.plain(
      label: t.common.delete,
      onPressed: widget.onDelete,
    );
    return switch (phase) {
      core.ModelPhase.installed when widget.onDelete != null => [delete],
      core.ModelPhase.damaged when widget.onDelete != null => [
        // The other one takes no place while the model is intact.
        install(t.models.repair),
        delete,
      ],
      core.ModelPhase.notInstalled => [
        install(failed ? t.models.retry : t.models.install),
      ],
      core.ModelPhase.paused => [cancel, install(t.models.resume)],
      core.ModelPhase.queued || core.ModelPhase.downloading => [
        cancel,
        pause(() => _run(() => models.pause(model.id))),
      ],
      core.ModelPhase.verifying ||
      core.ModelPhase.converting ||
      core.ModelPhase.checking => [cancel, pause(null)],
      core.ModelPhase.installed => [
        if (!widget.inUse && widget.onUse != null)
          FrostButton.outlined(
            label: widget.replaced ? t.models.useDownloaded : t.models.use,
            onPressed: widget.onUse,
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
  Widget build(BuildContext context) {
    final problem = model.problem?.code == ProblemCode.cancelled
        ? null
        : model.problem;
    final failure = model.phase == core.ModelPhase.damaged
        ? [
            t.models.damaged,
            if (widget.onDelete == null)
              t.models.damagedHint
            else
              t.models.repairHint,
          ].join('\n')
        : problem == null || _active
        ? null
        : problemText(problem);
    final badges = [
      FrostBadge(label: t.models.inUse, tone: FrostBadgeTone.positive),
      FrostBadge(label: t.models.ready),
    ];
    Widget facts(core.ModelEntry model, String size) => FrostText(
      [
        if (model.languages.isNotEmpty)
          [for (final code in model.languages) assetLanguages[code] ?? code]
              .join(t.common.listSeparator),
        size,
      ].join(' · '),
      role: FrostTextRole.footnote,
      tone: FrostTextTone.tertiary,
    );
    Widget toInstall(core.ModelEntry model) => facts(
      model,
      t.models.size(
        download: sizeText(model.downloadBytes),
        disk: sizeText(model.diskBytes),
      ),
    );
    Widget whenInstalled(core.ModelEntry model) => facts(
      model,
      t.models.installedSize(size: sizeText(model.installedBytes)),
    );
    Widget described(Widget below, [core.ModelEntry? other]) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostText(
          localized((other ?? model).descriptionJson),
          role: FrostTextRole.callout,
          tone: FrostTextTone.secondary,
        ),
        const SizedBox(height: FrostGap.inline),
        below,
      ],
    );
    final step = _step;
    final installed = model.phase == core.ModelPhase.installed;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: FrostText(
                widget.name ?? model.name,
                role: FrostTextRole.rowTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: FrostGap.related),
            Steady(
              reserve: badges,
              child: widget.inUse
                  ? badges.first
                  : installed
                  ? badges.last
                  : null,
            ),
          ],
        ),
        const SizedBox(height: FrostGap.inline),
        Steady(
          alignment: AlignmentDirectional.topStart,
          reserve: [
            for (final other in [model, ...widget.others]) ...[
              described(toInstall(other), other),
              described(whenInstalled(other), other),
              described(const FigureText('\n', maxLines: 2), other),
            ],
          ],
          child: failure != null
              ? FrostTooltip(
                  message: failure,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // The figures below stay where they were.
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Steady(reserve: [described(FigureText(step ?? ' '))]),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: FrostText(
                              failure,
                              role: FrostTextRole.footnote,
                              tone: FrostTextTone.negative,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (model.phase == core.ModelPhase.paused) _figures(),
                    ],
                  ),
                )
              : described(
                  step == null
                      ? installed
                            ? whenInstalled(model)
                            : toInstall(model)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FigureText(step),
                            if (model.phase != core.ModelPhase.queued)
                              _figures(),
                          ],
                        ),
                ),
        ),
      ],
    );
    final total = model.total.toDouble();
    final gaps = FrostGap.of(context);
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(gaps.rowInset),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final beside =
                  constraints.maxWidth >=
                  MediaQuery.textScalerOf(context)
                      .scale(_actionsBesideMinWidth);
              Widget row(List<Widget> actions) => Padding(
                padding: const EdgeInsets.only(left: FrostGap.related),
                child: FrostWrap(children: actions),
              );
              final slot = Steady(
                alignment: AlignmentDirectional.centerEnd,
                reserve: [
                  for (final phase in core.ModelPhase.values)
                    row(_actions(phase)),
                  row(_actions(core.ModelPhase.notInstalled, failed: true)),
                ],
                child: row(
                  _actions(model.phase, failed: model.problem != null),
                ),
              );
              return beside
                  ? Row(
                      children: [
                        Expanded(child: text),
                        slot,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        text,
                        const SizedBox(height: FrostGap.related),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: slot,
                        ),
                      ],
                    );
            },
          ),
        ),
        if (step != null && model.phase != core.ModelPhase.queued)
          Positioned(
            left: gaps.rowInset,
            right: gaps.rowInset,
            bottom: gaps.rowInset / 4,
            child: FrostProgressBar(
              value: total > 0 ? _done.toDouble() / total : 0,
              semanticLabel: widget.name ?? model.name,
            ),
          ),
      ],
    );
  }
}
