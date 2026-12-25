import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/draft.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/project_view.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/segment_list.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/ui/custom/waveform.dart';

/// The segment in view: listen, edit, compare versions and redo it.
class SegmentDetails extends ConsumerWidget {
  const SegmentDetails({
    required this.dubbing,
    required this.listFocus,
    this.onBack,
    super.key,
  });

  final Dubbing dubbing;
  final FocusNode listFocus;

  /// Uncovers the list again where the details lie over it.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = dubbing.active, draft = dubbing.draft;
    if (line == null || draft == null) {
      return Panel(child: Center(child: Note(t.production.emptyDetails)));
    }
    final library = ref.watch(choiceLibraryProvider);
    const inset = EdgeInsets.symmetric(horizontal: FrostGap.panelInset);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FrostGap.panelInset,
            FrostGap.related,
            FrostGap.related,
            FrostGap.related,
          ),
          child: _Header(
            dubbing: dubbing,
            line: line,
            choice: library.shownOf(line),
            engine: library.engineName(line.engine),
            onBack: onBack,
          ),
        ),
        const FrostDivider(),
        Expanded(
          child: SingleChildScrollView(
            // Another segment starts from its top.
            key: ObjectKey(line),
            padding: const EdgeInsets.symmetric(vertical: FrostGap.panelInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: inset,
                  child: _Player(dubbing: dubbing, line: line),
                ),
                Padding(
                  padding: inset,
                  child: _Facts(dubbing: dubbing, line: line),
                ),
                Padding(
                  padding: inset,
                  child: ListenableBuilder(
                    listenable: draft,
                    builder: (context, _) =>
                        _Captions(dubbing: dubbing, line: line, draft: draft),
                  ),
                ),
                const SizedBox(height: FrostGap.section),
                Padding(
                  padding: inset,
                  child: ListenableBuilder(
                    listenable: draft,
                    builder: (context, _) => _Timing(
                      dubbing: dubbing,
                      line: line,
                      draft: draft,
                      form: library.forms[line.engine],
                    ),
                  ),
                ),
                const SizedBox(height: FrostGap.section),
                Padding(
                  padding: inset,
                  child: _Versions(dubbing: dubbing, line: line),
                ),
              ],
            ),
          ),
        ),
        const FrostDivider(),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FrostGap.panelInset,
            vertical: FrostGap.group,
          ),
          child: ListenableBuilder(
            listenable: draft,
            builder: (context, _) =>
                _Footer(dubbing: dubbing, line: line, draft: draft),
          ),
        ),
      ],
    );
    return onBack == null
        ? Panel(child: content)
        : FrostSurface(
            role: FrostSurfaceRole.overlay,
            borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
            child: content,
          );
  }
}

/// Why the batch keeps a segment from being edited.
String holdReason(Hold hold) => switch (hold) {
  Hold.running => t.production.heldRunning,
  Hold.queued => t.production.heldQueued,
  Hold.context => t.production.heldContext,
};

String _hint(BuildContext context, String label, FrostShortcut shortcut) =>
    '$label (${shortcut.hintLabel(context)})';

class _Header extends ConsumerWidget {
  const _Header({
    required this.dubbing,
    required this.line,
    required this.choice,
    required this.engine,
    required this.onBack,
  });

  final Dubbing dubbing;
  final Line line;
  final String choice;
  final String engine;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final previous = dubbing.neighbour(-1), next = dubbing.neighbour(1);
    final hold = dubbing.hold(line);
    return Row(
      children: [
        if (onBack != null)
          FrostButton.icon(
            icon: icons.back,
            label: l.back,
            size: FrostControlSize.compact,
            onPressed: onBack,
          ),
        FrostText(
          l.segment(n: dubbing.activeIndex + 1),
          role: FrostTextRole.callout,
          weight: FrostTextWeight.semibold,
          maxLines: 1,
        ),
        const SizedBox(width: FrostGap.related),
        Expanded(
          child: FrostTooltip(
            message: '${line.role} · $choice · $engine',
            child: FrostText(
              choice,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
              content: true,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        FrostButton.icon(
          icon: icons.chevronUp,
          label: l.previousSegment,
          tooltip: _hint(context, l.previousSegment, previousKey),
          size: FrostControlSize.compact,
          onPressed: previous == null
              ? null
              : () => openSegment(context, dubbing, previous),
        ),
        FrostButton.icon(
          icon: icons.chevronDown,
          label: l.nextSegment,
          tooltip: _hint(context, l.nextSegment, nextKey),
          size: FrostControlSize.compact,
          onPressed: next == null
              ? null
              : () => openSegment(context, dubbing, next),
        ),
        FrostButton.icon(
          icon: line.locked ? AppIcons.lock : AppIcons.unlock,
          label: line.locked ? l.unlock : l.lock,
          tooltip: hold == null ? null : holdReason(hold),
          selected: line.locked,
          size: FrostControlSize.compact,
          onPressed: dubbing.working || hold != null
              ? null
              : () async {
                  if (!await settleEdits(context, dubbing)) return;
                  await attempt(
                    () => dubbing.change(() {
                      line.locked = !line.locked;
                      if (line.locked) line.pending = line.selected = false;
                    }, of: [line]),
                  );
                },
        ),
        FrostMenuAnchor(
          entries: _more(context, ref),
          builder: (context, focus, toggle) => FrostButton.icon(
            icon: icons.more,
            label: t.common.more,
            size: FrostControlSize.compact,
            onPressed: dubbing.working ? null : toggle,
          ),
        ),
      ],
    );
  }

  List<FrostMenuEntry> _more(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final lines = dubbing.lines, script = dubbing.project!;
    final i = dubbing.activeIndex;
    if (i < 0) return const [];
    final next = i + 1 < lines.length ? lines[i + 1] : null;
    final free = !line.locked;
    // The order and extent of the segments stay as the batch found them.
    final idle = !dubbing.busy;
    final blocked = idle ? null : l.heldProject;
    final hold = dubbing.hold(line);
    final held = hold == null ? null : holdReason(hold);
    final continuing = script.continuation != 'off';
    final cap = dubbing.budget(line);
    final wanted = min(dubbing.plan.limit, cap);
    final assisted = i == 0 || continuing
        ? null
        : line.assistedBy(lines[i - 1]);
    final original = line.take == null
        ? null
        : p.setExtension(line.take!.path, '.original.wav');
    // Every structural change settles the edits in the editor first.
    void run(FutureOr<void> Function() action) =>
        settleEdits(context, dubbing).then((settled) {
          if (settled) attempt(action);
        });
    void change(VoidCallback action) => run(() => dubbing.change(action));
    void mark(VoidCallback action) =>
        run(() => dubbing.change(action, of: [line]));
    return [
      if (free && line.captions.length > 1)
        FrostMenuSubmenu(
          l.splitAfter,
          leading: FrostGlyph.icon(icons.textFormat),
          entries: [
            for (var at = 1; at < line.captions.length; at++)
              FrostMenuAction(
                '$at · ${line.captions[at - 1].trim().characters.take(24)}',
                enabled: idle,
                tooltip: blocked,
                onSelected: () => run(() => dubbing.split(i, at)),
              ),
          ],
        ),
      if (free && next != null)
        FrostMenuAction(
          l.mergeNext,
          leading: FrostGlyph.icon(AppIcons.merge),
          enabled: idle && line.compatible(next),
          tooltip: blocked,
          onSelected: () => change(() => script.merge(i)),
        ),
      if (free && (line.text.runes.length > wanted || line.failure != null))
        FrostMenuAction(
          l.reflow(n: wanted),
          leading: FrostGlyph.icon(icons.textFormat),
          enabled: idle,
          tooltip: blocked,
          onSelected: () => change(() => script.reflow(i, wanted)),
        ),
      if (free && i > 0)
        FrostMenuAction(
          l.moveUp,
          leading: FrostGlyph.icon(icons.chevronUp),
          enabled: idle,
          tooltip: blocked,
          onSelected: () =>
              change(() => lines.insert(i - 1, lines.removeAt(i))),
        ),
      if (free && next != null)
        FrostMenuAction(
          l.moveDown,
          leading: FrostGlyph.icon(icons.chevronDown),
          enabled: idle,
          tooltip: blocked,
          onSelected: () =>
              change(() => lines.insert(i + 1, lines.removeAt(i))),
        ),
      if (free && next != null)
        FrostMenuAction(
          l.keepBoundary,
          checked: line.boundaryAfter,
          enabled: hold == null,
          tooltip: held,
          onSelected: () =>
              mark(() => line.boundaryAfter = !line.boundaryAfter),
        ),
      if (free && line.engine == 'qwen3tts' && i > 0) ...[
        const FrostMenuDivider(),
        FrostMenuSection(
          header: l.contextGroup,
          entries: [
            FrostMenuAction(
              l.sceneStart,
              checked: line.sceneStart,
              enabled: hold == null,
              tooltip: held,
              onSelected: () => mark(() => line.sceneStart = !line.sceneStart),
            ),
            if (continuing && !line.sceneStart)
              FrostMenuAction(
                l.independentOnce,
                leading: FrostGlyph.icon(AppIcons.generate),
                enabled: idle,
                tooltip: blocked,
                onSelected: () =>
                    generateLines(context, dubbing, [line], independent: true),
              ),
            if (assisted != null)
              FrostMenuAction(
                l.assisted,
                leading: FrostGlyph.icon(AppIcons.generate),
                enabled: idle,
                tooltip: blocked,
                onSelected: () =>
                    generateLines(context, dubbing, [line], assisted: assisted),
              ),
          ],
        ),
      ],
      const FrostMenuDivider(),
      FrostMenuSection(
        entries: [
          if (original != null && File(original).existsSync())
            FrostMenuAction(
              l.original,
              leading: FrostGlyph.icon(icons.volumeOn),
              onSelected: () =>
                  ref.read(playbackProvider.notifier).toggle(original),
            ),
          FrostMenuAction(
            l.saveChoice,
            leading: FrostGlyph.icon(AppIcons.presets),
            onSelected: () => attempt(() => saveChoice(ref, line)),
          ),
          if (script.review(i) || line.ignored)
            FrostMenuAction(
              line.ignored ? l.unignore : l.ignore,
              leading: FrostGlyph.icon(line.ignored ? icons.eye : icons.eyeOff),
              enabled: hold == null,
              tooltip: held,
              onSelected: () => mark(() => line.ignored = !line.ignored),
            ),
        ],
      ),
      if (free) ...[
        const FrostMenuDivider(),
        FrostMenuAction(
          l.deleteSegment,
          leading: FrostGlyph.icon(icons.delete),
          enabled: idle,
          tooltip: blocked,
          destructive: true,
          onSelected: () => attempt(() {
            // The edits go with the segment; undoing brings back what was
            // applied.
            dubbing.draft?.reset();
            dubbing.change(() => lines.removeAt(i));
            FrostToast.actionableInfo(
              l.segmentDeleted(n: i + 1),
              actionLabel: t.common.undo,
              onAction: () => attempt(dubbing.undo),
            );
          }),
        ),
      ],
    ];
  }
}

class _Player extends ConsumerWidget {
  const _Player({required this.dubbing, required this.line});

  final Dubbing dubbing;
  final Line line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final index = dubbing.activeIndex;
    final ready = dubbing.readyClip(index);
    final take = line.take;
    final shown = ready ?? take?.path;
    final playback = ref.watch(playbackProvider);
    final active = ready != null && playback.path == ready;
    final playing = active && playback.playing;
    final label = playing ? t.common.pause : l.listen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            FrostButton.iconFilled(
              icon: playing ? icons.pause : icons.play,
              label: label,
              tooltip: _hint(context, label, listenKey),
              selected: playing,
              onPressed: take == null
                  ? null
                  : () => playSegment(ref, dubbing, index),
            ),
            const SizedBox(width: FrostGap.group),
            Expanded(
              child: Waveform(
                path: shown,
                progress: playback.progress,
                active: active,
              ),
            ),
            const SizedBox(width: FrostGap.related),
            SizedBox(
              width: 52 * textScale(context),
              child: take == null
                  ? null
                  : FrostText(
                      seconds(
                        active && playback.duration > Duration.zero
                            ? playback.duration.inMilliseconds / 1000
                            : take.duration,
                      ),
                      role: FrostTextRole.footnote,
                      tone: FrostTextTone.secondary,
                      tabular: true,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                    ),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.group),
        FrostHiddenFieldLabels(
          child: FrostPicker<ListenMode>.segmented(
            label: l.listenMode,
            size: FrostControlSize.compact,
            value: dubbing.listen,
            options: [
              FrostPickerOption(
                value: ListenMode.recording,
                label: l.recording,
              ),
              FrostPickerOption(
                value: ListenMode.processed,
                label: l.processed,
              ),
              FrostPickerOption(
                value: ListenMode.neighbours,
                label: l.neighbours,
              ),
            ],
            onChanged: (mode) => dubbing.update(() => dubbing.listen = mode),
          ),
        ),
        const SizedBox(height: FrostGap.group),
      ],
    );
  }
}

/// What to know about the segment: its place on the track, then anything that
/// needs attention. Both keep their room when there is nothing to say.
class _Facts extends StatelessWidget {
  const _Facts({required this.dubbing, required this.line});

  final Dubbing dubbing;
  final Line line;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final script = dubbing.project!;
    final i = dubbing.activeIndex;
    final meta = line.take?.meta;
    final offsets = timeline(dubbing.lines.take(i + 1).toList());
    final cap = dubbing.budget(line), size = line.text.runes.length;
    final seams = script.seams(i);
    final used = meta?['context_used'];
    final doubt = line.done && script.review(i) ? doubts(dubbing, i) : null;
    final place = [
      if (offsets.length == i + 2)
        l.onTrack(
          from: clock(offsets[i] / rate),
          to: clock(offsets[i + 1] / rate),
        ),
      if (used != null)
        switch (used) {
          'codes' => l.codesUsed,
          'audio' => l.audioUsed,
          'reset' => l.scopeReset,
          _ => l.noPrior,
        },
      if (used != null && meta?['_codec'] == null) l.noCarry,
    ].join(' · ');
    final hold = dubbing.hold(line);
    final facts = <(String, FrostTextTone)>[
      if (hold != null) (holdReason(hold), FrostTextTone.secondary),
      if (line.locked) (l.lockedNote, FrostTextTone.secondary),
      if (line.failure case final failure?) (failure, FrostTextTone.negative),
      if (size > cap)
        (l.overLimit(chars: size, limit: cap), FrostTextTone.caution),
      if (line.stale) (l.textChanged, FrostTextTone.caution),
      for (final text in doubt ?? const <String>[])
        if (text != l.seamShort && text != l.acceleratingShort)
          (text, FrostTextTone.caution),
      if (!line.ignored &&
          meta?['accelerating'] == true &&
          meta?['bad'] != false)
        (l.accelerating, FrostTextTone.caution),
      if (!line.ignored && script.brokenLink(i))
        (l.changedPrior, FrostTextTone.caution),
      if (!line.ignored && seams.isNotEmpty)
        (
          l.checkSeam(places: seams.join(t.common.listSeparator)),
          FrostTextTone.caution,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: FrostGap.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FixedLines(
            1,
            child: place.isEmpty
                ? null
                : FrostTooltip(message: place, child: FigureText(place)),
          ),
          FixedLines(
            2,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (text, tone) in facts) Note(text, tone: tone),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Captions extends StatelessWidget {
  const _Captions({
    required this.dubbing,
    required this.line,
    required this.draft,
  });

  final Dubbing dubbing;
  final Line line;
  final SegmentDraft draft;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final tokens = FrostThemeTokens.of(context);
    final enabled = dubbing.editable(line);
    final several = draft.fields.length > 1;
    final cuts = several && draft.matchesRecording;
    final unset = draft.fields
        .take(draft.fields.length - 1)
        .every((field) => field.cut == null);
    final suggested = draft.textChanged ? const <double>[] : line.suggestedCuts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PartTitle(
          l.script,
          note: several ? l.captionsCutHint : l.captionsHint,
          trailing: several
              ? FrostButton(
                  icon: FrostIconSet.of(context).check,
                  label: l.useCuts,
                  size: FrostControlSize.small,
                  onPressed: !enabled || !cuts || !unset || suggested.isEmpty
                      ? null
                      : () {
                          for (final (i, cut) in suggested.indexed) {
                            draft.setCut(draft.fields[i], cut);
                          }
                        },
                )
              : null,
        ),
        const SizedBox(height: FrostGap.related),
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surfaceInset,
            border: Border.all(color: tokens.line),
            borderRadius: FrostRadius.borderRadius(FrostRadius.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(FrostGap.inline),
            child: FrostHiddenFieldLabels(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, field) in draft.fields.indexed) ...[
                    FrostTextField(
                      key: ObjectKey(field),
                      controller: field.controller,
                      focusNode: field.focus,
                      label: l.caption(n: i + 1),
                      appearance: FrostFieldAppearance.subtle,
                      enabled: enabled,
                      maxLines: 12,
                    ),
                    if (i < draft.fields.length - 1)
                      _Cut(
                        line: line,
                        draft: draft,
                        field: field,
                        index: i,
                        available: cuts,
                        enabled: enabled && cuts,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (several) ...[
          const SizedBox(height: FrostGap.inline),
          FixedLines(
            2,
            child: !cuts || !unset
                ? null
                : Note(
                    suggested.isEmpty
                        ? l.estimatedCuts
                        : (jsonObject(line.take!.meta['alignment'])['safe'] ==
                                  true
                              ? l.suggestedCuts
                              : l.suggestedCutsUnsure)(
                            times: suggested
                                .map((cut) => seconds(cut, 2))
                                .join(t.common.listSeparator),
                          ),
                  ),
          ),
        ],
      ],
    );
  }
}

/// The boundary between two captions: its time plays the recording there.
class _Cut extends StatelessWidget {
  const _Cut({
    required this.line,
    required this.draft,
    required this.field,
    required this.index,
    required this.available,
    required this.enabled,
  });

  final Line line;
  final SegmentDraft draft;
  final CaptionField field;
  final int index;

  /// Whether times of the recording belong to the text as it is now.
  final bool available;
  final bool enabled;

  static const _step = .05;

  ReviewClip _clip(double at) => (
    path: line.take!.path,
    label: t.production.cutAt,
    start: Duration(milliseconds: max(0, (at * 1000).round() - 850)),
    end: Duration(
      milliseconds: (min(line.take!.duration, at + 1.4) * 1000).ceil(),
    ),
  );

  /// Where the boundary probably is: suggested, or by the share of the text.
  double get _guess {
    final suggested = line.suggestedCuts;
    if (index < suggested.length) return suggested[index];
    final sizes = [
      for (final field in draft.fields) field.controller.text.runes.length,
    ];
    final total = sizes.fold(0, (sum, n) => sum + n);
    final before = sizes.take(index + 1).fold(0, (sum, n) => sum + n);
    return total == 0 ? 0 : line.take!.duration * before / total;
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final cut = available ? field.cut : null;
    final rule = FrostThemeTokens.of(context).line;
    Widget unset(VoidCallback? onPressed) => FrostButton.plain(
      label: l.setCut,
      size: FrostControlSize.small,
      onPressed: onPressed,
    );
    Widget at(double? cut, VoidCallback? toggle) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cut == null)
          FrostButton(
            icon: FrostIconSet.of(context).play,
            label: seconds(0, 2),
            size: FrostControlSize.small,
            onPressed: null,
          )
        else
          MomentButton(_clip(cut), label: seconds(cut, 2)),
        FrostButton.icon(
          icon: FrostIconSet.of(context).edit,
          label: l.cutAt,
          size: FrostControlSize.small,
          onPressed: toggle,
        ),
      ],
    );
    final trigger = FrostPopover(
      title: l.cutAt,
      maxWidth: 280 * textScale(context),
      builder: (context, focus, toggle) => Steady(
        reserve: [unset(null), at(null, null)],
        child: cut != null
            ? at(cut, enabled ? toggle : null)
            : unset(
                enabled
                    ? () {
                        draft.setCut(
                          field,
                          double.parse(_guess.toStringAsFixed(2)),
                        );
                        toggle();
                      }
                    : null,
              ),
      ),
      contentBuilder: (context, close) => ListenableBuilder(
        listenable: draft,
        builder: (context, _) {
          final now = field.cut ?? _guess;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Note(l.cutHelp),
              const SizedBox(height: FrostGap.related),
              FrostHiddenFieldLabels(
                child: FrostNumberField(
                  label: l.cutAt,
                  value: double.parse(now.toStringAsFixed(2)),
                  max: double.parse(line.take!.duration.toStringAsFixed(2)),
                  step: _step,
                  decimals: 2,
                  unit: l.secondsUnit,
                  onChanged: (value) => draft.setCut(field, value.toDouble()),
                ),
              ),
              const SizedBox(height: FrostGap.related),
              FrostWrap(
                children: [
                  MomentButton(_clip(now), label: l.listenHere),
                  if (field.cut != null)
                    FrostButton.quiet(
                      label: l.clearCut,
                      size: FrostControlSize.small,
                      onPressed: () {
                        draft.setCut(field, null);
                        close();
                      },
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
    return Row(
      children: [
        const SizedBox(width: FrostGap.related),
        SizedBox(width: 16, child: _Rule(rule)),
        const SizedBox(width: FrostGap.related),
        trigger,
        const SizedBox(width: FrostGap.related),
        Expanded(child: _Rule(rule)),
        const SizedBox(width: FrostGap.related),
      ],
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: color, child: const SizedBox(height: 1));
}

class _Versions extends StatelessWidget {
  const _Versions({required this.dubbing, required this.line});

  final Dubbing dubbing;
  final Line line;

  static String _about(Take take) => [
    if (take.meta['seed'] case final Object seed)
      t.production.versionInfo(seed: seed),
    if (take.meta['role'] case final String role) role,
    for (final MapEntry(:key, :value) in take.params.entries)
      if (value != null && '$value'.isNotEmpty && !key.startsWith('_'))
        '$key: ${value is String && p.isAbsolute(value) ? p.basename(value) : value}',
    take.text,
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final tokens = FrostThemeTokens.of(context);
    final inUse = Padding(
      padding: const EdgeInsets.symmetric(horizontal: FrostGap.related),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FrostIcon(
            FrostIconSet.of(context).check,
            size: 16,
            color: tokens.accentInk,
          ),
          const SizedBox(width: FrostGap.inline),
          Note(l.inUse),
        ],
      ),
    );
    Widget use(VoidCallback? onPressed) => FrostButton.plain(
      label: l.useVersion,
      size: FrostControlSize.compact,
      onPressed: onPressed,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PartTitle(
          l.versions,
          note: line.takes.isEmpty
              ? l.stateMissing
              : l.versionsHint(n: line.takes.length),
        ),
        const SizedBox(height: FrostGap.related),
        for (final (i, take) in line.takes.indexed)
          DecoratedBox(
            decoration: BoxDecoration(
              color: i == line.chosen ? tokens.selectionFill : null,
              borderRadius: FrostRadius.borderRadius(FrostRadius.md),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Row(
                children: [
                  const SizedBox(width: FrostGap.inline),
                  ClipButton(take.path),
                  const SizedBox(width: FrostGap.inline),
                  Expanded(
                    child: FrostTooltip(
                      message: _about(take),
                      child: Wrap(
                        spacing: FrostGap.related,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FrostText(
                            'V${i + 1}',
                            weight: FrostTextWeight.semibold,
                          ),
                          Note(seconds(take.duration)),
                          if (take.meta['context_used'] == 'codes')
                            Note(l.codesUsed),
                          if (take.meta['context_used'] == 'audio')
                            Note(l.audioUsed),
                        ],
                      ),
                    ),
                  ),
                  Steady(
                    alignment: AlignmentDirectional.centerEnd,
                    reserve: [inUse, use(null)],
                    child: i == line.chosen
                        ? inUse
                        : use(
                            !dubbing.editable(line)
                                ? null
                                : () async {
                                    if (!await settleEdits(context, dubbing)) {
                                      return;
                                    }
                                    await attempt(
                                      () => dubbing.change(
                                        () => line.restore(i),
                                        of: [line],
                                      ),
                                    );
                                  },
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Timing extends StatelessWidget {
  const _Timing({
    required this.dubbing,
    required this.line,
    required this.draft,
    required this.form,
  });

  final Dubbing dubbing;
  final Line line;
  final SegmentDraft draft;
  final EngineDescription? form;

  double _value(String key) =>
      setting(draft.effects, key, (effectDefaults[key]! as num).toDouble());

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final last = identical(line, dubbing.lines.last);
    final enabled = dubbing.editable(line);
    final speed = _value('speed').toStringAsFixed(2);
    final open = dubbing.timingOpen;
    Widget restore() => FrostButton.quiet(
      label: t.common.restoreDefault,
      size: FrostControlSize.small,
      onPressed: enabled && trimEffects(draft.effects).isNotEmpty
          ? draft.clearEffects
          : null,
    );
    // Opening it leaves the heading where it is; the settings follow below.
    final header = LayoutBuilder(
      builder: (context, space) => Row(
        children: [
          Expanded(
            child: FrostClickSurface(
              onPressed: () => dubbing.update(() => dubbing.timingOpen = !open),
              shape: FrostClickShape.rounded(
                FrostRadius.borderRadius(FrostRadius.sm),
              ),
              child: Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: space.maxWidth * .55),
                    child: FrostText(
                      l.timing,
                      role: FrostTextRole.callout,
                      weight: FrostTextWeight.semibold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: FrostGap.inline),
                  FrostIcon(
                    open
                        ? FrostIconSet.of(context).chevronDown
                        : FrostIconSet.of(context).chevronRight,
                    size: 16,
                  ),
                  const SizedBox(width: FrostGap.related),
                  Expanded(
                    child: open
                        ? const SizedBox.shrink()
                        : FigureText(
                            last
                                ? l.timingSummaryLast(speed: speed)
                                : l.timingSummary(
                                    speed: speed,
                                    pause: _value('pause').toStringAsFixed(2),
                                  ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          // Closed, the button keeps its height but takes no width.
          if (open)
            restore()
          else
            ClipRect(
              child: Align(
                widthFactor: 0,
                child: Visibility(
                  visible: false,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: restore(),
                ),
              ),
            ),
        ],
      ),
    );
    if (!open) return header;
    Widget number(
      String key,
      String label,
      String unit,
      double min,
      double max,
      double step, [
      String? help,
    ]) => FrostNumberField(
      label: label,
      help: help,
      value: _value(key),
      min: min,
      max: max,
      step: step,
      unit: unit,
      decimals: step < .1 ? 2 : 1,
      onChanged: enabled
          ? (value) => draft.setEffect(key, value.toDouble())
          : null,
    );
    Widget toggle(String key, String label, [String? help]) => Padding(
      padding: const EdgeInsets.only(top: FrostGap.group),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [FrostText(label), if (help != null) Note(help)],
            ),
          ),
          FrostSwitch(
            value: draft.effects[key] == true,
            semanticLabel: label,
            onChanged: enabled ? (value) => draft.setEffect(key, value) : null,
          ),
        ],
      ),
    );
    final native = [
      for (final spec in form?.params ?? const <ParamSpec>[])
        if (const {
              'duration_sec',
              'duration_scale',
              'speed',
              'pause',
              'pitch',
              'prosody',
            }.contains(spec.key) &&
            spec.isVisible(line.params))
          '${spec.title} ${line.params[spec.key] ?? spec.defaultValue}',
    ];
    final fields = [
      number('speed', l.speed, l.speedUnit, .7, 1.4, .05),
      number('pitch', l.pitch, l.pitchUnit, -6, 6, .5),
      number('sentence', l.sentencePause, l.secondsUnit, 0, 3, .05),
      if (!last) number('pause', l.segmentPause, l.secondsUnit, 0, 5, .05),
      number('target', l.target, l.secondsUnit, 0, 600, .1, l.noTarget),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: FrostGap.related),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 300 * textScale(context) ? 2 : 1;
            final width =
                (box.maxWidth - FrostGap.group * (columns - 1)) / columns;
            return Wrap(
              spacing: FrostGap.group,
              runSpacing: FrostGap.group,
              children: [
                for (final field in fields)
                  SizedBox(width: width.floorToDouble(), child: field),
              ],
            );
          },
        ),
        toggle('lockGaps', l.lockGaps, l.lockGapsHint),
        toggle('normalize', l.normalize),
        const SizedBox(height: FrostGap.related),
        FixedLines(
          2,
          child: line.done && !draft.textChanged ? _result(last) : null,
        ),
        if (native.isNotEmpty) ...[
          const SizedBox(height: FrostGap.related),
          Note(l.nativeTiming(values: native.join(t.common.listSeparator))),
        ],
      ],
    );
  }

  Widget _result(bool last) {
    final l = t.production;
    final duration = line.take!.duration;
    final captions = draft.texts.length;
    if (captions == 0) return const SizedBox.shrink();
    try {
      final plan = lineTiming(duration, draft.effects, captions, last: last);
      return Note(
        l.timingResult(
          source: duration.toStringAsFixed(2),
          total: plan.total.toStringAsFixed(2),
          speed: plan.speed.toStringAsFixed(2),
        ),
      );
    } on RangeError {
      return Note(l.tooFar, tone: FrostTextTone.caution);
    }
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.dubbing,
    required this.line,
    required this.draft,
  });

  final Dubbing dubbing;
  final Line line;
  final SegmentDraft draft;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final enabled = dubbing.editable(line);
    final dirty = enabled && draft.dirty;
    final redo = line.take == null ? l.generateOne : l.redo;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: FrostGap.related,
        runSpacing: FrostGap.related,
        children: [
          FrostWrap(
            children: [
              FrostButton(
                label: l.revert,
                size: FrostControlSize.compact,
                onPressed: dirty ? draft.reset : null,
              ),
              FrostButton(
                icon: FrostIconSet.of(context).check,
                label: l.apply,
                tooltip: _hint(context, l.apply, applyKey),
                size: FrostControlSize.compact,
                onPressed: dirty ? () => attempt(dubbing.applyDraft) : null,
              ),
            ],
          ),
          FrostButton.tinted(
            icon: AppIcons.generate,
            label: redo,
            labelWidget: SteadyLabel(
              redo,
              others: [l.generateOne, l.redo],
              alignment: AlignmentDirectional.centerStart,
            ),
            tooltip: _hint(context, redo, redoKey),
            size: FrostControlSize.compact,
            onPressed: enabled && !dubbing.busy
                ? () => generateLines(context, dubbing, [line])
                : null,
          ),
        ],
      ),
    );
  }
}
