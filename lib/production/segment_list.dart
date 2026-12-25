import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/choice_menu.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/steady.dart';

/// How a segment stands, for its icon and the word beside it.
enum SegmentState { done, review, failed, running, queued, missing, stale }

SegmentState segmentState(Dubbing dubbing, int index) {
  final line = dubbing.lines[index];
  if (identical(dubbing.batch?.line, line)) return SegmentState.running;
  if (line.pending) return SegmentState.queued;
  if (line.failure != null) return SegmentState.failed;
  if (line.take == null) return SegmentState.missing;
  if (line.stale) return SegmentState.stale;
  return dubbing.project!.review(index)
      ? SegmentState.review
      : SegmentState.done;
}

/// What there is to listen for in a segment, one entry per doubt.
List<String> doubts(Dubbing dubbing, int index) {
  final l = t.production;
  final line = dubbing.lines[index], script = dubbing.project!;
  final meta = line.take?.meta;
  if (meta == null || line.ignored) return const [];
  final seams = script.seams(index);
  return [
    if (meta['bad'] == true) l.bad,
    if (meta['bad'] != false) ...[
      for (final finding in findings({
        ...jsonObject(meta['report']),
        'issues': meta['review'],
      }))
        if (finding['note'] != true) reason(finding),
      if (meta['accelerating'] == true) l.acceleratingShort,
    ],
    if (meta['warning'] case final Object warning) engineNote('$warning'),
    if (seams.isNotEmpty || script.brokenLink(index)) l.seamShort,
  ];
}

/// The project's segments, one per row. Rows have a fixed height, so hundreds
/// of them scroll without being built.
class SegmentList extends StatefulWidget {
  const SegmentList({
    required this.dubbing,
    required this.focusNode,
    required this.opensDetails,
    super.key,
  });

  final Dubbing dubbing;
  final FocusNode focusNode;
  final bool opensDetails;

  @override
  State<SegmentList> createState() => _SegmentListState();
}

class _SegmentListState extends State<SegmentList> {
  static const _rowHeight = 40.0;

  /// Kept free below the last row for the bar of the selection.
  static double _barSpace(BuildContext context) => 56 * textScale(context);
  final _scroll = ScrollController();
  (Line?, SegmentFilter)? _revealed;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_focusChanged);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_focusChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _focusChanged() => setState(() {});

  /// Scrolls just enough to show the active row.
  void _reveal(int row, double extent) {
    final shown = (widget.dubbing.active, widget.dubbing.filter);
    if (row < 0 || shown == _revealed) return;
    _revealed = shown;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final top = row * extent;
      final bottom = top + extent + _barSpace(context);
      if (top < position.pixels) {
        position.jumpTo(top);
      } else if (bottom > position.pixels + position.viewportDimension) {
        position.jumpTo(bottom - position.viewportDimension);
      }
    });
  }

  KeyEventResult _key(WidgetRef ref, KeyEvent event) {
    // Buttons inside the list keep their own keys.
    if (event is KeyUpEvent || !widget.focusNode.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final dubbing = widget.dubbing;
    void step(int by) {
      final next = dubbing.neighbour(by);
      if (next != null) openSegment(context, dubbing, next);
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        step(-1);
      case LogicalKeyboardKey.arrowDown:
        step(1);
      case LogicalKeyboardKey.space when event is KeyDownEvent:
        if (dubbing.active?.take != null) {
          playSegment(ref, dubbing, dubbing.activeIndex);
        }
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
          when event is KeyDownEvent:
        final index = dubbing.activeIndex;
        if (index < 0) return KeyEventResult.ignored;
        dubbing.select(index, open: true);
        // The field exists once details that were closed are on screen.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          dubbing.draft?.fields.first.focus.requestFocus();
        });
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Wide enough for the longest of [roles], up to a limit.
  static double _roleWidth(BuildContext context, Iterable<String> roles) {
    final scale = textScale(context);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final style = FrostTypography.of(context).style(FrostTextRole.body);
    var width = 52 * scale;
    for (final role in roles) {
      painter
        ..text = TextSpan(text: role, style: style)
        ..layout();
      width = max(width, painter.width.ceilToDouble());
    }
    painter.dispose();
    return min(width, 128 * scale);
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final dubbing = widget.dubbing;
    final extent = _rowHeight * textScale(context);
    final shown = dubbing.shown;
    final roleWidth = _roleWidth(context, dubbing.roles.keys);
    _reveal(shown.indexOf(dubbing.activeIndex), extent);
    return Panel(
      padding: const EdgeInsets.fromLTRB(
        FrostGap.related,
        FrostGap.related,
        FrostGap.related,
        FrostGap.related,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: FrostGap.inline),
            child: _Tools(dubbing: dubbing),
          ),
          if (shown.isEmpty)
            Expanded(
              child: Center(
                child: Note(switch (dubbing.filter) {
                  SegmentFilter.all => l.emptyProject,
                  SegmentFilter.unfinished => l.emptyUnfinished,
                  SegmentFilter.review => l.emptyReview,
                }),
              ),
            )
          else
            Expanded(
              child: _WithBar(
                bar: dubbing.selected.isEmpty
                    ? null
                    : _BatchTools(dubbing: dubbing),
                child: Consumer(
                  builder: (context, ref, _) => Focus(
                    focusNode: widget.focusNode,
                    onKeyEvent: (_, event) => _key(ref, event),
                    child: Semantics(
                      container: true,
                      label: l.segmentList,
                      // Rows are reached with the arrow keys, not one by one
                      // with Tab.
                      child: ExcludeFocus(
                        child: ListView.builder(
                          controller: _scroll,
                          padding: EdgeInsets.only(bottom: _barSpace(context)),
                          itemExtent: extent,
                          itemCount: shown.length,
                          itemBuilder: (context, row) {
                            final index = shown[row];
                            return SegmentRow(
                              key: ObjectKey(dubbing.lines[index]),
                              dubbing: dubbing,
                              index: index,
                              roleWidth: roleWidth,
                              active: index == dubbing.activeIndex,
                              focused:
                                  widget.focusNode.hasPrimaryFocus &&
                                  FocusManager.instance.highlightMode ==
                                      FocusHighlightMode.traditional,
                              onOpen: () async {
                                if (await openSegment(
                                  context,
                                  dubbing,
                                  index,
                                  open: widget.opensDetails,
                                )) {
                                  widget.focusNode.requestFocus();
                                }
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The actions for the selection, over the end of the list, so that choosing
/// segments moves none of them.
class _WithBar extends StatelessWidget {
  const _WithBar({required this.child, this.bar});

  final Widget child;
  final Widget? bar;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      if (bar != null)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: FrostSurface(
            role: FrostSurfaceRole.overlay,
            borderRadius: FrostRadius.borderRadius(FrostRadius.lg),
            child: Padding(
              padding: const EdgeInsets.all(FrostGap.related),
              child: bar,
            ),
          ),
        ),
    ],
  );
}

/// Selects every segment shown, or none.
class _SelectAll extends StatelessWidget {
  const _SelectAll({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final i in dubbing.shown)
        if (!dubbing.lines[i].locked) dubbing.lines[i],
    ];
    final chosen = dubbing.selected.length;
    final all = shown.isNotEmpty && shown.every((line) => line.selected);
    return FrostCheckbox(
      tristate: true,
      value: chosen == 0
          ? false
          : all
          ? true
          : null,
      semanticLabel: t.production.selectAll,
      onChanged: dubbing.working || shown.isEmpty
          ? null
          : (_) => dubbing.setSelected(all ? const [] : shown),
    );
  }
}

class _Tools extends StatelessWidget {
  const _Tools({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final scale = textScale(context);
    final icons = FrostIconSet.of(context);
    final review = dubbing.reviewable;
    final aligned = dubbing.lines.where((line) => line.canAlign).length;
    return Row(
      children: [
        _SelectAll(dubbing: dubbing),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 300 * scale),
              child: FrostHiddenFieldLabels(
                child: FrostPicker<SegmentFilter>.segmented(
                  label: l.segmentList,
                  size: FrostControlSize.compact,
                  value: dubbing.filter,
                  options: [
                    for (final (filter, label) in [
                      (SegmentFilter.all, l.all),
                      (SegmentFilter.unfinished, l.unfinished),
                      (SegmentFilter.review, l.review),
                    ])
                      FrostPickerOption(
                        value: filter,
                        label: countLabel(
                          label,
                          dubbing.count(filter),
                          dubbing.lines.length,
                        ),
                      ),
                  ],
                  onChanged: dubbing.showOnly,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: FrostGap.related),
        FrostButton.quiet(
          label: t.common.undo,
          tooltip: dubbing.batch != null && !dubbing.canUndo
              ? l.heldProject
              : null,
          size: FrostControlSize.compact,
          onPressed: dubbing.canUndo
              ? () async {
                  if (await settleEdits(context, dubbing)) {
                    await attempt(dubbing.undo);
                  }
                }
              : null,
        ),
        FrostMenuAnchor(
          entries: [
            FrostMenuAction(
              l.selectReview,
              leading: FrostGlyph.icon(AppIcons.warning),
              enabled: review.isNotEmpty,
              onSelected: () => dubbing
                ..setSelected(review)
                ..showOnly(SegmentFilter.review),
            ),
            FrostMenuAction(
              l.acceptBatch,
              leading: FrostGlyph.icon(icons.check),
              enabled: aligned > 0 && !dubbing.busy,
              tooltip: dubbing.batch == null ? null : l.heldProject,
              onSelected: () => acceptBoundaries(context, dubbing),
            ),
          ],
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
}

/// Uses every suggested caption boundary that is certain enough.
Future<void> acceptBoundaries(BuildContext context, Dubbing dubbing) async {
  if (!await settleEdits(context, dubbing)) return;
  final count = dubbing.lines.where((line) => line.canAlign).length;
  await attempt(() {
    dubbing.change(() {
      for (final line in dubbing.lines) {
        line.acceptAlignment();
      }
    });
    FrostToast.success(t.production.boundariesUsed(n: count));
  });
}

class _BatchTools extends ConsumerWidget {
  const _BatchTools({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final library = ref.watch(choiceLibraryProvider);
    final chosen = dubbing.selected;
    final busy = dubbing.busy;
    final assignable = dubbing.assignable(chosen);
    final first = chosen.first;
    void choose(Iterable<Line> lines) {
      if (lines.every((line) => line.locked)) {
        FrostToast.warning(l.nothingSelectable);
      } else {
        dubbing
          ..showOnly(SegmentFilter.all)
          ..setSelected(lines);
      }
    }

    final count = padCount(
      l.selectedCount(n: chosen.length),
      chosen.length,
      dubbing.lines.length,
    );
    final start = [
      const SizedBox(width: FrostGap.inline),
      FrostText.rich(
        FigureText.span(count),
        role: FrostTextRole.callout,
        weight: FrostTextWeight.semibold,
        tabular: true,
        semanticsLabel: plainFigures(count),
      ),
      const SizedBox(width: FrostGap.inline),
      FrostMenuAnchor(
        entries: [
          for (final MapEntry(key: role, value: lines) in dubbing.roles.entries)
            FrostMenuAction(
              role,
              detail: l.countSegments(n: lines.length),
              onSelected: () => choose(lines),
            ),
        ],
        builder: (context, focus, toggle) => FrostButton(
          icon: icons.user,
          label: l.byRole,
          chevron: FrostButtonChevron.down,
          size: FrostControlSize.compact,
          onPressed: dubbing.working ? null : toggle,
        ),
      ),
      FrostButton(
        icon: AppIcons.warning,
        label: l.selectFlagged,
        size: FrostControlSize.compact,
        onPressed: dubbing.working ? null : () => choose(dubbing.reviewable),
      ),
    ];
    final end = [
      ChoiceMenu(
        title: l.changeChoice,
        current: SpeechChoice.of(first, library.labelOf(first)),
        onChosen: (choice) =>
            changeChoice(context, ref, dubbing, chosen, choice),
        saveLabel: l.saveChoiceOf(n: dubbing.lines.indexOf(first) + 1),
        onSave: () => saveChoice(ref, first),
        builder: (context, focus, toggle) => FrostButton(
          icon: AppIcons.library,
          label: l.changeChoice,
          tooltip: dubbing.batch == null || assignable ? null : l.heldLines,
          chevron: FrostButtonChevron.down,
          size: FrostControlSize.compact,
          onPressed: assignable ? toggle : null,
        ),
      ),
      FrostButton.prominent(
        icon: AppIcons.generate,
        label: l.redoSelected,
        tooltip: dubbing.batch == null ? null : l.heldProject,
        size: FrostControlSize.compact,
        onPressed: busy ? null : () => generateLines(context, dubbing, chosen),
      ),
      FrostButton.icon(
        icon: icons.close,
        label: l.clearSelection,
        size: FrostControlSize.compact,
        onPressed: () => dubbing.setSelected(const []),
      ),
    ];
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: FrostGap.related,
      children: [
        FrostWrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: start,
        ),
        FrostWrap(crossAxisAlignment: WrapCrossAlignment.center, children: end),
      ],
    );
  }
}

class SegmentRow extends ConsumerWidget {
  const SegmentRow({
    required this.dubbing,
    required this.index,
    required this.roleWidth,
    required this.active,
    required this.focused,
    required this.onOpen,
    super.key,
  });

  final Dubbing dubbing;
  final int index;

  /// The room for the role, the same in every row.
  final double roleWidth;
  final bool active;
  final bool focused;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final tokens = FrostThemeTokens.of(context);
    final icons = FrostIconSet.of(context);
    final scale = textScale(context);
    final line = dubbing.lines[index];
    final state = segmentState(dubbing, index);
    final notes = state == SegmentState.review
        ? doubts(dubbing, index)
        : const <String>[];
    final over = line.text.runes.length > dubbing.budget(line);
    final (icon, color, label) = switch (state) {
      SegmentState.done => (icons.success, tokens.positiveInk, l.stateDone),
      SegmentState.review => (
        AppIcons.warning,
        tokens.cautionInk,
        l.stateReview,
      ),
      SegmentState.failed => (icons.error, tokens.negativeInk, l.stateFailed),
      SegmentState.running => (null, null, l.stateRunning),
      SegmentState.queued => (icons.clock, tokens.textSecondary, l.stateQueued),
      SegmentState.missing => (
        icons.remove,
        tokens.textSecondary,
        l.stateMissing,
      ),
      SegmentState.stale => (icons.edit, tokens.textSecondary, l.stateStale),
    };
    final (note, tone) = switch (state) {
      SegmentState.done => ('', FrostTextTone.secondary),
      SegmentState.review => (
        notes.isEmpty ? l.stateReview : notes.first,
        FrostTextTone.caution,
      ),
      SegmentState.failed => (label, FrostTextTone.negative),
      SegmentState.missing ||
      SegmentState.stale when over => (l.overShort, FrostTextTone.caution),
      _ => (label, FrostTextTone.secondary),
    };
    final take = line.take;
    final width = MediaQuery.sizeOf(context).width;
    return FrostClickSurface(
      onPressed: onOpen,
      shape: FrostClickShape.rounded(FrostRadius.borderRadius(FrostRadius.md)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: active ? tokens.selectionFill : null,
          borderRadius: FrostRadius.borderRadius(FrostRadius.md),
          border: active && focused
              ? Border.all(color: tokens.focus, width: 2)
              : null,
        ),
        child: Row(
          children: [
            // A locked segment cannot be chosen; its lock takes the place.
            Steady(
              alignment: Alignment.center,
              reserve: [
                if (line.locked)
                  FrostCheckbox(
                    value: false,
                    semanticLabel: '',
                    onChanged: (_) {},
                  ),
              ],
              child: line.locked
                  ? FrostTooltip(
                      message: l.lockedHint,
                      child: FrostIcon(
                        AppIcons.lock,
                        size: 16,
                        color: tokens.textSecondary,
                        semanticLabel: l.lockedHint,
                      ),
                    )
                  : FrostCheckbox(
                      value: line.selected,
                      semanticLabel: l.selectSegment(n: index + 1),
                      onChanged: dubbing.working
                          ? null
                          : (value) => dubbing.update(
                              () => line.selected = value ?? false,
                            ),
                    ),
            ),
            SizedBox(
              width: 28 * scale,
              child: FrostText(
                '${index + 1}',
                role: FrostTextRole.footnote,
                tone: FrostTextTone.secondary,
                tabular: true,
                textAlign: TextAlign.end,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: FrostGap.related),
            SizedBox(
              width: 18,
              child: Center(
                child: icon == null
                    ? FrostActivityIndicator(
                        size: FrostControlSize.small,
                        semanticLabel: label,
                      )
                    : FrostTooltip(
                        message: label,
                        child: FrostIcon(
                          icon,
                          size: 16,
                          color: color,
                          semanticLabel: label,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: FrostGap.related),
            SizedBox(
              width: roleWidth,
              child: FrostTooltip(
                message: line.role,
                child: FrostText(
                  line.role,
                  tone: FrostTextTone.secondary,
                  content: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: FrostGap.related),
            Expanded(
              child: FrostText(
                line.text,
                content: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // The text has all the room that the note and the length leave.
            if (note.isNotEmpty) ...[
              const SizedBox(width: FrostGap.group),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (width < 1100 * scale ? 72 : 104) * scale,
                ),
                child: FrostTooltip(
                  message: notes.length > 1 ? notes.join('\n') : note,
                  child: FrostText(
                    note,
                    role: FrostTextRole.footnote,
                    tone: tone,
                    content: true,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            if (take != null) ...[
              const SizedBox(width: FrostGap.related),
              SizedBox(
                width: 48 * scale,
                child: FrostText(
                  seconds(take.duration),
                  role: FrostTextRole.footnote,
                  tone: FrostTextTone.secondary,
                  tabular: true,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                ),
              ),
            ],
            const SizedBox(width: FrostGap.inline),
            SizedBox(
              width: 36,
              child: state == SegmentState.failed && !line.locked
                  ? FrostButton.icon(
                      icon: icons.refresh,
                      label: l.retry,
                      size: FrostControlSize.compact,
                      onPressed: dubbing.busy
                          ? null
                          : () => generateLines(context, dubbing, [line]),
                    )
                  : take == null
                  ? null
                  : ClipButton(take.path),
            ),
          ],
        ),
      ),
    );
  }
}
