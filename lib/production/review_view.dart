import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/inspection.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/readings.dart';
import 'package:tts_studio/production/segment_list.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/models.dart' show ModelPhase;
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/quality.dart' show CheckStage;

/// Results of checking the recordings, beside the segments rather than among
/// them.
class ReviewView extends ConsumerWidget {
  const ReviewView({required this.dubbing, super.key});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inspection = dubbing.inspection;
    return ListenableBuilder(
      listenable: inspection,
      builder: (context, _) {
        final l = t.production;
        final icons = FrostIconSet.of(context);
        final rows = inspection.rows;
        final folder = inspection.folderRows != null;
        final doubtful = rows.where(suspect).toList();
        final shown = inspection.shown;
        final running = inspection.running;
        final idle = !running && !dubbing.busy;
        final marked = rows.where((row) => row['bad'] != null).toList();
        final wrong = marked
            .where(
              (row) =>
                  row['bad'] == false && jsonList(row['issues']).isNotEmpty,
            )
            .length;
        final missed = marked
            .where(
              (row) => row['bad'] == true && jsonList(row['issues']).isEmpty,
            )
            .length;
        void check() => attempt(() => checkRecordings(context, dubbing));
        // Reports of the same kind say once what they leave out.
        final checked = rows.where((row) => row['checked'] != false).length;
        final without = withoutWords(rows).length;
        final basic = without > 0 && without == checked;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: FrostGap.panelInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final title = Row(
                    children: [
                      FrostButton.plain(
                        icon: icons.back,
                        label: l.toSegments,
                        size: FrostControlSize.compact,
                        onPressed: () => dubbing.show(DubbingView.project),
                      ),
                      const SizedBox(width: FrostGap.group),
                      FrostText(l.qcTitle, role: FrostTextRole.headline),
                      const SizedBox(width: FrostGap.group),
                      Expanded(
                        child: _Summary(
                          rows.isEmpty
                              ? running
                                    ? l.checking
                                    : l.qcIdle
                              : (switch ((folder, basic)) {
                                  (true, true) => l.qcFolderSummaryBasic,
                                  (true, false) => l.qcFolderSummary,
                                  (false, true) => l.qcSummaryBasic,
                                  (false, false) => l.qcSummary,
                                })(
                                  n: rows.length,
                                  bad: padFigures(
                                    doubtful.length,
                                    figures(rows.length),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  );
                  final buttons = Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: FrostGap.related,
                    children: [
                      FrostButton(
                        icon: AppIcons.settings,
                        label: l.qcSettings,
                        size: FrostControlSize.compact,
                        onPressed: running
                            ? null
                            : () => _settings(context, inspection),
                      ),
                      FrostMenuAnchor(
                        entries: [
                          FrostMenuAction(
                            l.checkFolder,
                            leading: FrostGlyph.icon(icons.folder),
                            onSelected: () => attempt(() async {
                              final chosen = await FilePicker.pickDirectory(
                                dialogTitle: l.checkFolder,
                              );
                              if (chosen == null || !context.mounted) return;
                              await checkRecordings(
                                context,
                                dubbing,
                                folder: chosen.toFilePath(),
                              );
                            }),
                          ),
                          FrostMenuAction(
                            l.qcBasicOnly,
                            leading: FrostGlyph.icon(AppIcons.inspect),
                            enabled: inspection.speech,
                            onSelected: () =>
                                attempt(() => inspection.check(basic: true)),
                          ),
                          FrostMenuAction(
                            l.projectReport,
                            leading: FrostGlyph.icon(AppIcons.production),
                            enabled: folder,
                            onSelected: inspection.showProject,
                          ),
                          FrostMenuAction(
                            l.selectSuspects,
                            leading: FrostGlyph.icon(AppIcons.warning),
                            enabled: !folder && doubtful.isNotEmpty,
                            onSelected: () => dubbing.update(
                              () => selectSuspects(dubbing.project!, rows),
                            ),
                          ),
                        ],
                        builder: (context, focus, toggle) =>
                            FrostButton.iconFilled(
                              icon: icons.more,
                              label: t.common.more,
                              size: FrostControlSize.compact,
                              onPressed: idle ? toggle : null,
                            ),
                      ),
                      FrostButton(
                        icon: AppIcons.inspect,
                        label: running
                            ? l.checking
                            : rows.isEmpty || folder
                            ? l.check
                            : l.checkAgain,
                        labelWidget: SteadyLabel(
                          running
                              ? l.checking
                              : rows.isEmpty || folder
                              ? l.check
                              : l.checkAgain,
                          others: [l.checking, l.check, l.checkAgain],
                          alignment: AlignmentDirectional.centerStart,
                        ),
                        size: FrostControlSize.compact,
                        onPressed: idle ? check : null,
                      ),
                    ],
                  );
                  return box.maxWidth < 760 * textScale(context)
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            title,
                            const SizedBox(height: FrostGap.related),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: buttons,
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: title),
                            const SizedBox(width: FrostGap.group),
                            buttons,
                          ],
                        );
                },
              ),
              const SizedBox(height: FrostGap.group),
              _Checks(dubbing: dubbing, rows: rows),
              const SizedBox(height: FrostGap.group),
              if (rows.isEmpty)
                Expanded(
                  child: Center(
                    child: running
                        ? FrostActivityIndicator(semanticLabel: l.checking)
                        : FrostEmptyState(
                            icon: AppIcons.inspect,
                            title: l.qcEmptyTitle,
                            message: l.qcEmpty,
                            actionLabel: l.check,
                            onAction: idle ? check : null,
                          ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: FrostGap.panelInset),
                    itemCount: shown.length + 2,
                    itemBuilder: (context, at) {
                      final i = at - 1;
                      return at == 0
                          ? Padding(
                              padding: const EdgeInsets.only(
                                bottom: FrostGap.group,
                              ),
                              child: _Tools(
                                dubbing: dubbing,
                                shown: shown,
                                doubtful: doubtful.length,
                                total: rows.length,
                                folder: folder,
                              ),
                            )
                          : i < shown.length
                          ? Padding(
                              padding: const EdgeInsets.only(
                                bottom: FrostGap.group,
                              ),
                              child: _Result(
                                dubbing: dubbing,
                                row: shown[i],
                                enabled: idle,
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.all(FrostGap.inline),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (doubtful.isEmpty)
                                    Note(
                                      without == 0
                                          ? l.qcNoDoubts
                                          : basic
                                          ? l.qcNoDoubtsBasic
                                          : l.qcNoDoubtsPart(n: without),
                                    )
                                  else if (basic && shown.length < rows.length)
                                    Note(
                                      l.qcRestBasic(
                                        n: checked - doubtful.length,
                                      ),
                                    ),
                                  Note(
                                    marked.isEmpty
                                        ? l.qcReference
                                        : l.labelled(
                                            n: marked.length,
                                            wrong: wrong,
                                            missed: missed,
                                          ),
                                  ),
                                ],
                              ),
                            );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _settings(BuildContext context, Inspection inspection) async {
    final l = t.production;
    final readings = Readings(inspection.aliases);
    var device = inspection.device;
    // Not a form dialog: its fields must stay the same while it is open.
    await showFrostDialog<void>(
      context: context,
      builder: (context) => FrostDialog(
        title: l.qcSettingsTitle,
        actions: [
          FrostDialogAction(
            label: t.common.cancel,
            role: FrostButtonRole.cancel,
          ),
          FrostDialogAction(
            label: t.common.save,
            isDefault: true,
            onPressed: () async {
              final aliases = readings.validate();
              if (aliases == null) return false;
              await inspection.save(aliases: aliases, device: device);
              return true;
            },
          ),
        ],
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ReadingsTable(readings),
            const SizedBox(height: FrostGap.group),
            StatefulBuilder(
              builder: (context, update) => FrostPicker<String>.menu(
                label: l.qcDevice,
                value: device,
                options: [
                  FrostPickerOption(value: 'auto', label: l.qcDeviceAuto),
                  const FrostPickerOption(value: 'cuda:0', label: 'CUDA 0'),
                  const FrostPickerOption(value: 'cuda:1', label: 'CUDA 1'),
                  const FrostPickerOption(value: 'cpu', label: 'CPU'),
                ],
                onChanged: (value) => update(() => device = value),
              ),
            ),
            const SizedBox(height: FrostGap.related),
            Note(l.qcDeviceHelp),
          ],
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => readings.dispose());
  }
}

/// What is or can be checked, how the check or the installation of its model
/// goes, and what to do next. It keeps its height in every state.
class _Checks extends ConsumerWidget {
  const _Checks({required this.dubbing, required this.rows});

  final Dubbing dubbing;
  final List<Json> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final tokens = FrostThemeTokens.of(context);
    final inspection = dubbing.inspection;
    final model = ref.watch(speechModelProvider).value;
    final models = ref.read(speechModelProvider.notifier);
    final engines = ref.watch(engineStatesProvider).values.any(isRunning);
    final idle = !dubbing.busy;
    final size = sizeText(model?.downloadBytes ?? BigInt.zero);
    Widget button(FrostIconData? icon, String label, VoidCallback? onPressed) =>
        FrostButton(
          icon: icon,
          label: label,
          size: FrostControlSize.compact,
          onPressed: onPressed,
        );
    void install() => attempt(inspection.install);
    void retry() => attempt(inspection.retry);
    Widget download() =>
        button(icons.download, l.qcDownload(size: size), install);
    Widget resume() => button(icons.download, t.models.resume, install);
    Widget repair() => button(icons.download, t.models.repair, install);
    Widget again() =>
        button(icons.refresh, t.models.retry, idle ? retry : null);
    Widget pause(VoidCallback? onPressed) =>
        button(icons.pause, t.models.pause, onPressed);
    Widget stop() => button(AppIcons.stop, l.qcStop, inspection.stop);
    Widget memory() => FrostWrap(
      children: [
        button(
          null,
          l.qcUseCpu,
          idle ? () => attempt(() => inspection.retry(device: 'cpu')) : null,
        ),
        if (engines)
          button(
            null,
            l.qcStopEngines,
            idle ? () => attempt(inspection.retryWithoutEngines) : null,
          )
        else
          again(),
      ],
    );

    Widget leading = FrostIcon(
      icons.info,
      size: 16,
      color: tokens.textSecondary,
    );
    final wait = FrostActivityIndicator(
      size: FrostControlSize.small,
      semanticLabel: l.checking,
    );
    final failed = FrostIcon(icons.error, size: 16, color: tokens.negativeInk);
    final String title, note;
    Widget? actions;
    double? progress;
    if (inspection.running) {
      final now = inspection.progress;
      final n = now?.total ?? 0;
      final done = padFigures(now?.done ?? 0, figures(n));
      leading = wait;
      title = switch (now?.stage) {
        null || CheckStage.measuring => l.qcMeasuring(done: done, n: n),
        CheckStage.recognizing => l.qcRecognizing(done: done, n: n),
        CheckStage.aligning => l.qcAligning(done: done, n: n),
      };
      note = l.qcRunningNote;
      progress = n == 0 ? 0 : now!.done / n;
      actions = stop();
    } else if (inspection.failure case final failure?) {
      leading = failed;
      title = l.qcFailed;
      final code = failure is Problem ? failure.code : null;
      note = switch (code) {
        ProblemCode.outOfMemory => l.qcOutOfMemory,
        _ when _gpu.contains(code) => l.qcGpuUnavailable,
        ProblemCode.engineExited => l.qcExited,
        ProblemCode.engineLibraryMissing || ProblemCode.cudaLibraryMissing =>
          l.qcLibraryMissing(name: (failure as Problem).detail),
        ProblemCode.engineLibraryMismatch || ProblemCode.cudaLibraryMismatch =>
          l.qcLibraryMismatch(name: (failure as Problem).detail),
        _ => errorText(failure),
      };
      actions =
          code == ProblemCode.outOfMemory ||
              code == ProblemCode.cudaLibraryMissing ||
              code == ProblemCode.cudaLibraryMismatch ||
              _gpu.contains(code)
          ? memory()
          : again();
    } else {
      final then = inspection.pending ? ' · ${l.qcThenCheck}' : '';
      final (done, total) = progressSizes(
        model?.done ?? BigInt.zero,
        model?.total ?? BigInt.zero,
      );
      final problem = model?.problem?.code == ProblemCode.cancelled
          ? null
          : model?.problem;
      switch (model?.phase) {
        case ModelPhase.queued ||
            ModelPhase.downloading ||
            ModelPhase.verifying ||
            ModelPhase.converting ||
            ModelPhase.checking:
          leading = wait;
          title = l.qcDownloading;
          final downloading = model!.phase == ModelPhase.downloading;
          note =
              switch (model.phase) {
                ModelPhase.queued => t.models.queued,
                ModelPhase.verifying => t.models.verifying,
                ModelPhase.checking => t.models.checking,
                _ => '$done / $total',
              } +
              then;
          if (model.total > BigInt.zero) {
            progress = model.done.toDouble() / model.total.toDouble();
          }
          actions = pause(
            downloading || model.phase == ModelPhase.queued
                ? () => attempt(models.pause)
                : null,
          );
        case ModelPhase.damaged:
          leading = failed;
          title = l.qcDamaged;
          note = l.qcDamagedNote;
          actions = repair();
        case ModelPhase.paused || ModelPhase.notInstalled when problem != null:
          leading = failed;
          title = l.qcDownloadFailed;
          note = problemText(problem);
          actions = resume();
        case ModelPhase.paused:
          leading = FrostIcon(icons.pause, size: 16);
          title = l.qcPaused;
          note = '$done / $total$then';
          actions = resume();
        case ModelPhase.installed:
          final checked = rows.where((row) => row['checked'] != false).length;
          final without = withoutWords(rows).length;
          final fallback = inspection.fallback;
          final fellBack = switch (fallback?.code) {
            null => null,
            ProblemCode.cudaLibraryMissing || ProblemCode.cudaLibraryMismatch =>
              l.qcFellBackLibrary(name: fallback!.detail),
            ProblemCode.driverMissing ||
            ProblemCode.driverOutdated ||
            ProblemCode.gpuUnusable => l.qcFellBackDriver,
            _ => l.qcFellBackGpu,
          };
          leading = FrostIcon(
            icons.success,
            size: 16,
            color: tokens.positiveInk,
          );
          if (checked == 0) {
            title = l.qcReady;
            note = l.qcReadyNote;
          } else if (without > 0) {
            leading = FrostIcon(
              icons.info,
              size: 16,
              color: tokens.textSecondary,
            );
            title = l.qcPart(n: without);
            final long = rows.where((row) => row['unread'] == 'long').length;
            note =
                fellBack ?? (long > 0 ? l.qcPartLong(n: long) : l.qcPartNote);
          } else {
            title = l.qcFull;
            note = fellBack ?? l.qcReference;
          }
        case ModelPhase.notInstalled || null:
          final basic = withoutWords(rows).isNotEmpty;
          title = basic ? l.qcNotSpeech : l.qcOnlyBasic;
          note = basic ? l.qcNotSpeechNote : l.qcOnlyBasicNote;
          if (model != null) actions = download();
      }
    }
    return StatusStrip(
      leading: leading,
      title: title,
      note: note,
      noteLines: 2,
      actions: actions,
      progress: progress,
      reserve: [
        download(),
        resume(),
        repair(),
        pause(null),
        stop(),
        FrostWrap(
          children: [
            button(null, l.qcUseCpu, null),
            Steady(
              reserve: [again()],
              child: button(null, l.qcStopEngines, null),
            ),
          ],
        ),
      ],
    );
  }
}

/// Why the graphics card cannot be used, apart from missing files.
const _gpu = {
  ProblemCode.gpuUnavailable,
  ProblemCode.gpuUnusable,
  ProblemCode.gpuUnsupported,
  ProblemCode.driverMissing,
  ProblemCode.driverOutdated,
};

/// What the check found, or the recording heard while going through them.
class _Summary extends ConsumerWidget {
  const _Summary(this.text);

  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playbackProvider.select((s) => s.review));
    return FigureText(playing ?? text);
  }
}

class _Tools extends ConsumerWidget {
  const _Tools({
    required this.dubbing,
    required this.shown,
    required this.doubtful,
    required this.total,
    required this.folder,
  });

  final Dubbing dubbing;
  final List<Json> shown;
  final int doubtful, total;
  final bool folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final inspection = dubbing.inspection;
    final playing = ref.watch(playbackProvider.select((s) => s.review != null));
    final chosen = dubbing.selected.length, most = dubbing.lines.length;
    Widget play(VoidCallback? onPressed) => FrostButton.plain(
      icon: icons.play,
      label: l.playAll,
      size: FrostControlSize.compact,
      onPressed: onPressed,
    );
    Widget stop(VoidCallback? onPressed) => FrostButton.plain(
      icon: AppIcons.stop,
      label: l.stopPlaying,
      size: FrostControlSize.compact,
      onPressed: onPressed,
    );
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: FrostGap.group,
      runSpacing: FrostGap.related,
      children: [
        SizedBox(
          width: 220 * textScale(context),
          child: FrostHiddenFieldLabels(
            child: FrostPicker<bool>.segmented(
              label: l.qcTitle,
              size: FrostControlSize.compact,
              value: inspection.onlyDoubtful,
              options: [
                FrostPickerOption(
                  value: true,
                  label: countLabel(l.doubtful, doubtful, total),
                ),
                FrostPickerOption(value: false, label: '${l.all} $total'),
              ],
              onChanged: (value) => inspection.show(doubtful: value),
            ),
          ),
        ),
        FrostWrap(
          children: [
            Steady(
              reserve: [play(null), stop(null)],
              child: playing
                  ? stop(() => ref.read(playbackProvider.notifier).stop())
                  : play(
                      shown.isEmpty
                          ? null
                          : () => ref.read(playbackProvider.notifier).review([
                              for (final row in shown) reviewClip(row),
                            ]),
                    ),
            ),
            FrostButton.plain(
              icon: icons.check,
              label: l.acceptBatch,
              size: FrostControlSize.compact,
              onPressed:
                  folder ||
                      dubbing.busy ||
                      !dubbing.lines.any((line) => line.canAlign)
                  ? null
                  : () => acceptBoundaries(context, dubbing),
            ),
            FrostButton.prominent(
              icon: AppIcons.generate,
              label: l.redoChosen(n: chosen),
              labelWidget: SteadyLabel(
                padCount(l.redoChosen(n: chosen), chosen, most),
                others: [l.redoChosen(n: most)],
                alignment: AlignmentDirectional.centerStart,
              ),
              size: FrostControlSize.compact,
              onPressed: chosen == 0 || dubbing.busy
                  ? null
                  : () {
                      final jobs = dubbing.selected;
                      dubbing
                        ..setSelected(const [])
                        ..show(DubbingView.project);
                      generateLines(context, dubbing, jobs);
                    },
            ),
          ],
        ),
      ],
    );
  }
}

/// One checked recording: what was found, where to listen, and the verdict.
class _Result extends StatelessWidget {
  const _Result({
    required this.dubbing,
    required this.row,
    required this.enabled,
  });

  final Dubbing dubbing;
  final Json row;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final inspection = dubbing.inspection;
    final line = reviewLine(dubbing.project, row);
    final plan = row.containsKey('alignment')
        ? jsonObject(row['alignment'])
        : null;
    final cuts = [
      for (final cut in jsonList(plan?['cuts']))
        if (cut is num) cut.toDouble(),
    ];
    final measured = [
      if (row['f0'] != null) l.pitchValue(hz: row['f0']!),
      if (row['similarity'] != null) l.similarity(n: row['similarity']!),
      p.basename(row['path'] as String),
    ].join('\n');
    final number = row['number'];
    Widget use(VoidCallback? onPressed) => FrostButton(
      icon: icons.check,
      label: l.useCuts,
      size: FrostControlSize.compact,
      onPressed: onPressed,
    );
    Widget see(VoidCallback? onPressed) => FrostButton(
      label: l.goSee,
      size: FrostControlSize.compact,
      onPressed: onPressed,
    );
    return Panel(
      padding: const EdgeInsets.all(FrostGap.panelInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: FrostGap.related,
            children: [
              FrostWrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ClipButton(row['path'] as String, label: l.whole),
                  if (line != null && !line.locked) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FrostCheckbox(
                          value: line.selected,
                          semanticLabel: l.redoOne,
                          onChanged: enabled
                              ? (value) => dubbing.update(
                                  () => line.selected = value ?? false,
                                )
                              : null,
                        ),
                        ExcludeSemantics(child: FrostText(l.redoOne)),
                      ],
                    ),
                    const SizedBox(width: FrostGap.inline),
                  ],
                  FrostTooltip(
                    message: measured,
                    child: FrostText(
                      number is int
                          ? l.segment(n: number)
                          : p.basename(row['path'] as String),
                      role: FrostTextRole.callout,
                      weight: FrostTextWeight.semibold,
                      content: true,
                    ),
                  ),
                  if (row['role'] case final String role)
                    FrostText(
                      role,
                      tone: FrostTextTone.secondary,
                      content: true,
                    ),
                ],
              ),
              FrostWrap(
                children: [
                  for (final bad in [false, true])
                    FrostButton(
                      label: bad ? l.bad : l.good,
                      selected: row['bad'] == bad,
                      size: FrostControlSize.compact,
                      onPressed: enabled
                          ? () => inspection.mark(row, bad: bad)
                          : null,
                    ),
                  if (line != null)
                    FrostButton.plain(
                      icon: line.ignored ? icons.eye : icons.eyeOff,
                      label: line.ignored ? l.unignore : l.ignoreShort,
                      labelWidget: SteadyLabel(
                        line.ignored ? l.unignore : l.ignoreShort,
                        others: [l.unignore, l.ignoreShort],
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      size: FrostControlSize.compact,
                      onPressed: enabled ? () => inspection.ignore(line) : null,
                    ),
                ],
              ),
            ],
          ),
          if ((row['text'] as String).isNotEmpty) ...[
            const SizedBox(height: FrostGap.inline),
            FrostText(row['text'] as String, content: true),
          ],
          if (unread(row)) ...[
            const SizedBox(height: FrostGap.related),
            Note(row['unread'] == 'long' ? l.qcTooLong : l.qcUnread),
          ],
          for (final finding in findings(row))
            Padding(
              padding: const EdgeInsets.only(top: FrostGap.related),
              child: Row(
                children: [
                  MomentButton(
                    reviewClip(row, finding),
                    label: finding['start'] is num
                        ? seconds((finding['start']! as num).toDouble())
                        : l.whole,
                  ),
                  const SizedBox(width: FrostGap.group),
                  Expanded(child: FrostText(reason(finding), content: true)),
                ],
              ),
            ),
          if (row['heard'] case final String heard) ...[
            const SizedBox(height: FrostGap.related),
            Note(l.heard(text: heard)),
          ],
          if (plan != null) ...[
            const SizedBox(height: FrostGap.group),
            const FrostDivider(),
            const SizedBox(height: FrostGap.group),
            Row(
              children: [
                Expanded(
                  child: FrostWrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // A basic check leaves what a full one found before.
                      FrostText(
                        wordsChecked(row) ? l.suggestAt : l.suggestBefore,
                      ),
                      for (final cut in cuts)
                        MomentButton(
                          reviewClip(row, {'start': cut}),
                          label: seconds(cut, 2),
                        ),
                      FrostText(
                        plan['safe'] == true ? l.suggestSure : l.suggestUnsure,
                      ),
                    ],
                  ),
                ),
                if (line != null)
                  Steady(
                    alignment: AlignmentDirectional.centerEnd,
                    reserve: [use(null), see(null)],
                    child: line.canAlign
                        ? use(
                            enabled
                                ? () => attempt(
                                    () => dubbing.change(line.acceptAlignment),
                                  )
                                : null,
                          )
                        : see(
                            () => dubbing
                              ..select(dubbing.lines.indexOf(line), open: true)
                              ..show(DubbingView.project),
                          ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
