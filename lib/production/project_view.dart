import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/audio.dart' show rate, timeline;
import 'package:tts_studio/production/export_dialog.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/segment_details.dart';
import 'package:tts_studio/production/segment_list.dart';
import 'package:tts_studio/production/voice_menu.dart';
import 'package:tts_studio/production/voices.dart';
import 'package:tts_studio/production/widgets.dart';

/// Keys of the project page, also shown in the tooltips of their buttons.
const previousKey = FrostShortcut(LogicalKeyboardKey.arrowUp, alt: true);
const nextKey = FrostShortcut(LogicalKeyboardKey.arrowDown, alt: true);
const applyKey = FrostShortcut(LogicalKeyboardKey.enter, primary: true);
const redoKey = FrostShortcut(
  LogicalKeyboardKey.enter,
  primary: true,
  shift: true,
);
const listenKey = FrostShortcut(LogicalKeyboardKey.keyP, primary: true);

/// An open project: its segments on the left and the one in view on the
/// right. Where both do not fit, the details slide over the list.
class ProjectView extends ConsumerStatefulWidget {
  const ProjectView({required this.dubbing, super.key});

  final Dubbing dubbing;

  @override
  ConsumerState<ProjectView> createState() => _ProjectViewState();
}

class _ProjectViewState extends ConsumerState<ProjectView> {
  static const _besideFrom = 940.0;
  static const _detailsWidth = 380.0, _overlayWidth = 440.0;
  final _list = FocusNode(debugLabel: 'segments');

  @override
  void initState() {
    super.initState();
    _list.requestFocus();
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  Dubbing get _dubbing => widget.dubbing;

  Future<void> _step(int step) async {
    final next = _dubbing.neighbour(step);
    if (next != null) await openSegment(context, _dubbing, next);
  }

  void _redo() {
    final line = _dubbing.active;
    if (line == null || line.locked) return;
    generateLines(context, _dubbing, [line]);
  }

  void _escape() {
    if (_list.hasPrimaryFocus) {
      if (_dubbing.detailsOpen) {
        _dubbing.update(() => _dubbing.detailsOpen = false);
      }
    } else {
      _list.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dubbing = _dubbing;
    return FrostShortcuts(
      bindings: {
        previousKey: () => _step(-1),
        nextKey: () => _step(1),
        applyKey: () => attempt(() {
          if (dubbing.draft?.dirty ?? false) dubbing.applyDraft();
        }),
        redoKey: _redo,
        listenKey: () {
          if (dubbing.active != null) {
            playSegment(ref, dubbing, dubbing.activeIndex);
          }
        },
        const FrostShortcut(LogicalKeyboardKey.escape): _escape,
      },
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = textScale(context);
          final beside = box.maxWidth >= _besideFrom * scale;
          final selecting = dubbing.selected.isNotEmpty;
          final details = beside && !selecting;
          final list = SegmentList(
            dubbing: dubbing,
            focusNode: _list,
            // Choosing a row is what opens the details that cover the list.
            opensDetails: !details,
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              FrostGap.panelInset,
              0,
              FrostGap.panelInset,
              FrostGap.panelInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(dubbing: dubbing, narrow: !beside),
                const SizedBox(height: FrostGap.group),
                _Strip(dubbing: dubbing),
                if (dubbing.lines.isNotEmpty)
                  _Roles(dubbing: dubbing, narrow: !beside),
                const SizedBox(height: FrostGap.group),
                Expanded(
                  child: details
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: list),
                            const SizedBox(width: FrostGap.group),
                            SizedBox(
                              width: _detailsWidth * scale,
                              child: SegmentDetails(
                                dubbing: dubbing,
                                listFocus: _list,
                              ),
                            ),
                          ],
                        )
                      : Stack(
                          children: [
                            Positioned.fill(
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: list,
                              ),
                            ),
                            if (dubbing.detailsOpen && dubbing.active != null)
                              Positioned(
                                top: 0,
                                bottom: 0,
                                right: 0,
                                width: min(_overlayWidth * scale, box.maxWidth),
                                child: SegmentDetails(
                                  dubbing: dubbing,
                                  listFocus: _list,
                                  onBack: () {
                                    dubbing.update(
                                      () => dubbing.detailsOpen = false,
                                    );
                                    _list.requestFocus();
                                  },
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.dubbing, required this.narrow});

  final Dubbing dubbing;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final script = dubbing.project!;
    final total = dubbing.lines.length;
    final done = dubbing.done;
    final complete = total > 0 && done == total;
    final offsets = complete ? timeline(dubbing.lines) : const <int>[];
    final length = offsets.length == total + 1 ? offsets.last / rate : null;
    final waiting = dubbing.remaining;
    final jobs = waiting.isEmpty ? dubbing.missing : waiting;
    final selecting = dubbing.selected.isNotEmpty;
    final busy = dubbing.busy;
    final icons = FrostIconSet.of(context);
    final exportHint = complete ? null : l.exportBlocked(n: total - done);
    final VoidCallback? export = !complete || busy
        ? null
        : () async {
            if (await settleEdits(context, dubbing) && context.mounted) {
              await showExport(context, dubbing);
            }
          };
    final generate = jobs.isEmpty || busy
        ? null
        : () => generateLines(context, dubbing, jobs);
    final generateLabel = waiting.isEmpty
        ? l.generateRest(n: jobs.length)
        : l.continueQueue(n: jobs.length);
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: _ProjectMenu(dubbing: dubbing, title: script.title),
              ),
              const SizedBox(width: FrostGap.group),
              Flexible(
                child: FrostText(
                  narrow
                      ? '$done / $total'
                      : length == null
                      ? l.progress(done: done, n: total)
                      : l.progressLength(
                          done: done,
                          n: total,
                          time: clock(length),
                        ),
                  tone: FrostTextTone.secondary,
                  tabular: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: FrostGap.related),
        for (final (icon, label, hint, action, main) in [
          (
            AppIcons.inspect,
            l.inspect,
            null,
            total == 0
                ? null
                : () async {
                    if (await settleEdits(context, dubbing)) {
                      dubbing.show(DubbingView.review);
                    }
                  },
            false,
          ),
          (AppIcons.export, l.export, exportHint, export, complete),
        ]) ...[
          if (narrow && !main)
            FrostButton.iconFilled(
              icon: icon,
              label: label,
              tooltip: hint == null ? label : '$label · $hint',
              size: FrostControlSize.compact,
              onPressed: action,
            )
          else if (main && !selecting)
            FrostButton.prominent(
              icon: icon,
              label: label,
              size: FrostControlSize.compact,
              onPressed: action,
            )
          else
            FrostButton(
              icon: icon,
              label: label,
              tooltip: hint,
              size: FrostControlSize.compact,
              onPressed: action,
            ),
          const SizedBox(width: FrostGap.related),
        ],
        if (jobs.isNotEmpty) ...[
          // One main action at a time: redoing the selection takes over.
          if (selecting)
            FrostButton(
              icon: AppIcons.generate,
              label: generateLabel,
              size: FrostControlSize.compact,
              onPressed: generate,
            )
          else
            FrostButton.prominent(
              icon: AppIcons.generate,
              label: generateLabel,
              size: FrostControlSize.compact,
              onPressed: generate,
            ),
          const SizedBox(width: FrostGap.related),
        ],
        FrostMenuAnchor(
          entries: _options(context),
          builder: (context, focus, toggle) => FrostButton.iconFilled(
            icon: icons.chevronDown,
            label: l.generateOptions,
            size: FrostControlSize.compact,
            onPressed: busy ? null : toggle,
          ),
        ),
      ],
    );
  }

  List<FrostMenuEntry> _options(BuildContext context) {
    final l = t.production;
    final script = dubbing.project!;
    final failed = dubbing.failed;
    void continuity(String mode) => attempt(() {
      dubbing.update(() {
        script.continuation = mode;
        if (mode != 'off') dubbing.byVoice = false;
      });
      dubbing.save();
    });
    return [
      FrostMenuAction(
        l.retryFailed,
        leading: FrostGlyph.icon(FrostIconSet.of(context).refresh),
        detail: failed.isEmpty ? null : l.countSegments(n: failed.length),
        enabled: failed.isNotEmpty,
        onSelected: () => generateLines(context, dubbing, failed),
      ),
      if (dubbing.usesQwen) ...[
        if (script.continuation == 'off')
          FrostMenuSection(
            header: l.qwenOnly,
            entries: [
              FrostMenuAction(
                l.byVoice,
                checked: dubbing.byVoice,
                onSelected: () =>
                    dubbing.update(() => dubbing.byVoice = !dubbing.byVoice),
              ),
            ],
          ),
        FrostMenuSection(
          header: '${l.continuity} · ${l.qwenOnly}',
          entries: [
            for (final (mode, label) in [
              ('off', l.continuityOff),
              ('codes', l.continuityCodes),
              ('audio', l.continuityAudio),
            ])
              FrostMenuAction(
                label,
                checked: script.continuation == mode,
                tooltip: mode == 'off' ? null : l.continuityHint,
                onSelected: () => continuity(mode),
              ),
          ],
        ),
      ],
    ];
  }
}

class _ProjectMenu extends StatelessWidget {
  const _ProjectMenu({required this.dubbing, required this.title});

  final Dubbing dubbing;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final busy = dubbing.busy;
    return FrostMenuAnchor(
      entries: [
        FrostMenuAction(
          l.newProject,
          leading: FrostGlyph.icon(icons.add),
          enabled: !busy,
          onSelected: () async {
            if (await settleEdits(context, dubbing)) {
              dubbing.show(DubbingView.start);
            }
          },
        ),
        FrostMenuAction(
          l.open,
          leading: FrostGlyph.icon(icons.folder),
          enabled: !busy,
          onSelected: () => openProject(context, dubbing),
        ),
        FrostMenuAction(
          l.recent,
          leading: FrostGlyph.icon(AppIcons.history),
          enabled: !busy,
          onSelected: () => openLast(context, dubbing, previous: true),
        ),
        const FrostMenuDivider(),
        FrostMenuAction(
          l.rename,
          leading: FrostGlyph.icon(icons.edit),
          enabled: !busy,
          onSelected: () => _rename(context),
        ),
        FrostMenuAction(
          l.showFolder,
          leading: FrostGlyph.icon(AppIcons.openFolder),
          onSelected: () => openInExplorer(dubbing.project!.folder.path),
        ),
      ],
      builder: (context, focus, toggle) => FrostTooltip(
        message: dubbing.project!.folder.path,
        child: FrostClickSurface(
          focusNode: focus,
          onPressed: toggle,
          shape: FrostClickShape.rounded(
            FrostRadius.borderRadius(FrostRadius.sm),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FrostGap.inline,
              vertical: FrostGap.inline / 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FrostText(
                    title,
                    role: FrostTextRole.headline,
                    content: true,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: FrostGap.inline),
                FrostIcon(icons.chevronDown, size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final name = TextEditingController(text: title);
    await showFrostFormDialog(
      context: context,
      title: t.production.rename,
      submitLabel: t.common.save,
      sections: [
        FrostFormSection(
          children: [
            FrostTextField(
              controller: name,
              label: t.production.projectName,
              autofocus: true,
            ),
          ],
        ),
      ],
      onSubmit: () {
        if (name.text.trim().isEmpty) return false;
        attempt(() => dubbing.rename(name.text));
        return true;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => name.dispose());
  }
}

/// What the queue is doing, above the segments; nothing while it is idle.
class _Strip extends ConsumerWidget {
  const _Strip({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    final batch = dubbing.batch;
    final remaining = dubbing.remaining.length;
    final review = dubbing.count(SegmentFilter.review);
    final failed = dubbing.failed;
    final Widget leading;
    final String title, note;
    final actions = <Widget>[];
    double? progress;
    if (batch != null) {
      final number = batch.line == null
          ? 1
          : dubbing.lines.indexOf(batch.line!) + 1;
      final loading = batch.loading;
      leading = FrostActivityIndicator(
        size: FrostControlSize.small,
        semanticLabel: l.stateRunning,
      );
      title = loading == null
          ? l.generating(n: number)
          : l.loadingEngine(name: loading, n: number);
      note = l.batchNote(step: max(1, batch.step), total: batch.total);
      progress = max(0, batch.step - 1) / batch.total;
      if (batch.total > 1 && !batch.cancelled) {
        actions.add(
          FrostButton.plain(
            icon: icons.pause,
            label: batch.pausing ? l.pausing : l.pauseAfter,
            size: FrostControlSize.compact,
            onPressed: batch.pausing ? null : dubbing.pause,
          ),
        );
      }
      actions.add(
        FrostButton.plain(
          icon: icons.close,
          label: batch.cancelled ? l.cancelling : t.common.cancel,
          size: FrostControlSize.compact,
          onPressed: batch.cancelled ? null : dubbing.cancel,
        ),
      );
    } else if (remaining > 0) {
      leading = FrostIcon(icons.pause, size: 16);
      title = l.paused;
      note = l.pausedNote(n: remaining);
      actions.add(
        FrostButton.plain(
          icon: icons.close,
          label: l.clearQueue,
          size: FrostControlSize.compact,
          onPressed: dubbing.busy ? null : () => attempt(dubbing.clearQueue),
        ),
      );
    } else if (failed.isNotEmpty) {
      leading = FrostIcon(
        icons.error,
        size: 16,
        color: FrostThemeTokens.of(context).negativeInk,
      );
      title = l.someFailed(n: failed.length);
      note = l.someFailedNote;
      actions.add(
        FrostButton.plain(
          icon: icons.refresh,
          label: l.retry,
          size: FrostControlSize.compact,
          onPressed: dubbing.busy
              ? null
              : () => generateLines(context, dubbing, failed),
        ),
      );
    } else if (dubbing.finished) {
      leading = FrostIcon(
        icons.success,
        size: 16,
        color: FrostThemeTokens.of(context).positiveInk,
      );
      title = l.finished;
      note = review == 0 ? l.finishedClean : l.finishedReview(n: review);
      if (review > 0 && dubbing.filter != SegmentFilter.review) {
        actions.add(
          FrostButton.plain(
            label: l.onlyReview,
            size: FrostControlSize.compact,
            onPressed: () =>
                dubbing.update(() => dubbing.filter = SegmentFilter.review),
          ),
        );
      }
    } else {
      return const SizedBox.shrink();
    }
    final text = Row(
      children: [
        SizedBox(width: 20, child: Center(child: leading)),
        const SizedBox(width: FrostGap.related),
        Expanded(
          child: Wrap(
            spacing: FrostGap.related,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FrostText(
                title,
                role: FrostTextRole.callout,
                weight: FrostTextWeight.semibold,
              ),
              Note(note),
            ],
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: FrostGap.group),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FrostGap.group,
                vertical: FrostGap.related,
              ),
              child: LayoutBuilder(
                builder: (context, box) =>
                    box.maxWidth < 620 * textScale(context)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          text,
                          FrostWrap(children: actions),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: text),
                          ...actions,
                        ],
                      ),
              ),
            ),
            if (progress != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FrostGap.group,
                  0,
                  FrostGap.group,
                  FrostGap.related,
                ),
                child: FrostProgressBar(value: progress, semanticLabel: title),
              ),
          ],
        ),
      ),
    );
  }
}

/// The project's roles with their voices; many of them fold into a few.
class _Roles extends ConsumerStatefulWidget {
  const _Roles({required this.dubbing, required this.narrow});

  final Dubbing dubbing;
  final bool narrow;

  @override
  ConsumerState<_Roles> createState() => _RolesState();
}

class _RolesState extends ConsumerState<_Roles> {
  static const _shown = 5, _shownNarrow = 3;
  var _all = false;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final dubbing = widget.dubbing;
    final library = ref.watch(voiceLibraryProvider);
    final roles = dubbing.roles;
    final limit = widget.narrow ? _shownNarrow : _shown;
    final folds = roles.length > limit;
    final scale = textScale(context);
    final chips = [
      FrostText(l.roles, tone: FrostTextTone.secondary),
      const SizedBox(width: FrostGap.inline),
      for (final MapEntry(key: role, value: lines)
          in _all || !folds ? roles.entries : roles.entries.take(limit))
        _RoleChip(dubbing: dubbing, role: role, lines: lines, library: library),
    ];
    final actions = [
      if (folds)
        FrostButton.plain(
          label: _all ? l.fewerRoles : l.allRoles(n: roles.length),
          size: FrostControlSize.compact,
          onPressed: () => setState(() => _all = !_all),
        ),
      FrostButton.plain(
        icon: FrostIconSet.of(context).add,
        label: l.append,
        size: FrostControlSize.compact,
        onPressed: dubbing.busy
            ? null
            : () async {
                if (await settleEdits(context, dubbing)) {
                  dubbing.openScript(append: true);
                }
              },
      ),
    ];
    Widget wrap(List<Widget> children) => FrostWrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
    if (!folds || !_all) return wrap([...chips, ...actions]);
    // The roles scroll, the buttons stay in view.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 128 * scale),
          child: SingleChildScrollView(child: wrap(chips)),
        ),
        wrap(actions),
      ],
    );
  }
}

class _RoleChip extends ConsumerWidget {
  const _RoleChip({
    required this.dubbing,
    required this.role,
    required this.lines,
    required this.library,
  });

  final Dubbing dubbing;
  final String role;
  final List<Line> lines;
  final VoiceLibrary library;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final names = {for (final line in lines) library.shownOf(line)};
    final engines = {for (final line in lines) library.engineName(line.engine)};
    final voice = names.length == 1 ? names.single : l.mixedVoices;
    final first = lines.first;
    return VoiceMenu(
      title: l.voiceFor(role: role),
      current: VoiceChoice.of(first, library.labelOf(first)),
      onChosen: (voice) => changeVoice(context, ref, dubbing, lines, voice),
      saveLabel: l.saveVoiceOf(n: dubbing.lines.indexOf(first) + 1),
      onSave: () => saveVoice(ref, first),
      builder: (context, focus, toggle) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 320 * textScale(context)),
        child: FrostButton.outlined(
          label: '$role $voice ${l.countSegments(n: lines.length)}',
          labelWidget: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FrostText(
                  role,
                  weight: FrostTextWeight.semibold,
                  content: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FrostGap.related),
              Flexible(
                child: FrostText(
                  voice,
                  tone: FrostTextTone.secondary,
                  content: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FrostGap.related),
              Note(l.countSegments(n: lines.length)),
            ],
          ),
          chevron: FrostButtonChevron.down,
          size: FrostControlSize.compact,
          tooltip: [
            '$role · ${names.join(t.common.listSeparator)}',
            engines.join(t.common.listSeparator),
          ].join('\n'),
          onPressed: dubbing.busy ? null : toggle,
        ),
      ),
    );
  }
}
