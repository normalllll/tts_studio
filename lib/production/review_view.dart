import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/inspection.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/segment_list.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/steady.dart';

/// Results of checking the recordings, beside the segments rather than among
/// them.
class ReviewView extends ConsumerWidget {
  const ReviewView({required this.dubbing, super.key});

  final Dubbing dubbing;

  Future<void> _check(Future<bool> Function() check) => attempt(() async {
    if (!await check()) FrostToast.warning(t.production.changedTakes);
  });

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
        void check() => _check(inspection.checkProject);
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
                              : folder
                              ? l.qcFolderSummary(
                                  n: rows.length,
                                  bad: doubtful.length,
                                )
                              : l.qcSummary(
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
                              if (chosen == null) return;
                              await _check(
                                () =>
                                    inspection.checkFolder(chosen.toFilePath()),
                              );
                            }),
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
                                  if (shown.isEmpty) Note(l.qcNoDoubts),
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
    final fields = {
      for (final key in ['python', 'root', 'asr', 'aliases'])
        key: TextEditingController(text: inspection.value(key)),
    };
    var speaker = inspection.speaker;
    Widget path(String key, String label, {String? help}) => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: FrostTextField(controller: fields[key], label: label),
        ),
        const SizedBox(width: FrostGap.inline),
        FrostButton.icon(
          icon: FrostIconSet.of(context).folder,
          label: label,
          onPressed: () => attempt(() async {
            final chosen = key == 'python'
                ? (await FilePicker.pickFile(
                    type: FileType.custom,
                    allowedExtensions: ['exe'],
                  ))?.path
                : (await FilePicker.pickDirectory(dialogTitle: label))
                      ?.toFilePath();
            if (chosen != null) fields[key]!.text = chosen;
          }),
        ),
      ],
    );
    await showFrostFormDialog(
      context: context,
      title: l.qcSettingsTitle,
      submitLabel: t.common.save,
      sections: [
        FrostFormSection(
          children: [
            path('python', l.python),
            Note(l.pythonHelp),
            path('asr', l.whisper),
            Note(l.whisperHelp),
            FrostTextField(
              controller: fields['aliases'],
              label: l.aliases,
              help: l.aliasesHelp,
              maxLines: 4,
            ),
          ],
        ),
        StatefulBuilder(
          builder: (context, update) => FrostFormSection(
            children: [
              FrostCheckboxRow(
                title: l.speaker,
                subtitle: l.speakerHelp,
                value: speaker,
                onChanged: (value) => update(() => speaker = value ?? false),
              ),
              if (speaker) path('root', l.root),
            ],
          ),
        ),
      ],
      onSubmit: () async {
        await inspection.save({
          for (final MapEntry(:key, :value) in fields.entries)
            key: value.text.trim(),
          'speaker': '$speaker',
        });
        return true;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final field in fields.values) {
        field.dispose();
      }
    });
  }
}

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
                      FrostText(l.suggestAt),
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
