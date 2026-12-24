import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/history/details.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/history/reference.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/ui/custom/waveform.dart';

String formatDuration(double seconds) =>
    _formatIn(seconds, longForm: seconds.round() >= 60);

String _formatIn(double seconds, {required bool longForm}) {
  final whole = seconds.round();
  return longForm
      ? '${whole ~/ 60}:${(whole % 60).toString().padLeft(2, '0')}'
      : '${seconds.toStringAsFixed(1)}s';
}

/// The clip length, or "position / length" while it plays. The label always
/// takes the width of the longer form, so the waveform beside it keeps its
/// size when playback starts and stops.
class _PlaybackTime extends StatelessWidget {
  const _PlaybackTime({required this.position, required this.total});

  /// Seconds played, or null when the clip is not playing.
  final double? position;
  final double total;

  @override
  Widget build(BuildContext context) {
    final length = formatDuration(total);
    final longForm = total.round() >= 60;
    FrostText label(String text) => FrostText(
      text,
      role: FrostTextRole.footnote,
      tone: FrostTextTone.secondary,
      tabular: true,
    );
    return Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [
        ExcludeSemantics(
          child: Visibility.maintain(
            visible: false,
            child: label('$length / $length'),
          ),
        ),
        label(
          position == null
              ? length
              : '${_formatIn(position!.clamp(0, total), longForm: longForm)} / $length',
        ),
      ],
    );
  }
}

/// Today's results show the time only; older ones the date as well.
String formatTime(int ms) {
  final time = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final clock = '${two(time.hour)}:${two(time.minute)}';
  if (time.year == now.year && time.month == now.month && time.day == now.day) {
    return clock;
  }
  return t.history.date(month: time.month, day: time.day, time: clock);
}

/// History sources and how the history filter names them.
Map<String, String> get historySources => {
  'studio': t.history.manual,
  'jianying': t.app.jianying,
  'gateway': 'API',
};

/// The surface and rows of a result, the same size for every result.
class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.sound,
    required this.text,
    required this.about,
    this.badges = const [],
    this.actions = const [],
    this.details,
  });

  final Widget sound;
  final String text;
  final Widget about;
  final List<Widget> badges, actions;
  final Widget? details;

  @override
  Widget build(BuildContext context) {
    Widget lines(String text) => FrostText(
      text,
      content: true,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    return FrostSurface(
      role: FrostSurfaceRole.module,
      edge: FrostSurfaceEdge.none,
      elevated: false,
      borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
      child: Padding(
        padding: const EdgeInsets.all(FrostGap.panelInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sound,
            const SizedBox(height: FrostGap.group),
            Steady(
              alignment: AlignmentDirectional.topStart,
              reserve: [lines('\n')],
              child: lines(text),
            ),
            const SizedBox(height: FrostGap.related),
            // What does not fit is in the details; the actions keep their
            // place at the end.
            Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, space) => Row(
                      children: [
                        for (final badge in badges) ...[
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: space.maxWidth * .75 / badges.length,
                            ),
                            child: badge,
                          ),
                          const SizedBox(width: FrostGap.related),
                        ],
                        Flexible(child: about),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: FrostGap.related),
                ...actions,
              ],
            ),
            ?details,
          ],
        ),
      ),
    );
  }
}

/// The place of a result that is being generated, or could not be.
class PendingResultCard extends StatelessWidget {
  const PendingResultCard({
    required this.text,
    required this.failed,
    super.key,
  });

  final String text;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final icons = FrostIconSet.of(context);
    return _CardFrame(
      sound: Row(
        children: [
          FrostButton.iconFilled(
            icon: icons.play,
            label: t.common.play,
            onPressed: null,
          ),
          const SizedBox(width: FrostGap.group),
          const Expanded(child: SizedBox(height: Waveform.height)),
        ],
      ),
      text: text,
      about: FigureText(
        failed ? t.synthesis.generationFailed : t.synthesis.generating,
        tone: failed ? FrostTextTone.negative : FrostTextTone.tertiary,
      ),
      actions: [
        for (final (icon, label) in [
          (AppIcons.openFolder, t.history.openFolder),
          (icons.delete, t.common.delete),
          (icons.more, t.common.more),
        ])
          FrostButton.icon(
            icon: icon,
            label: label,
            size: FrostControlSize.compact,
            onPressed: null,
          ),
      ],
    );
  }
}

/// One generated clip: play and seek, its text, where it came from, and the
/// actions on it. How it was made expands below.
class ResultCard extends ConsumerStatefulWidget {
  const ResultCard({required this.entry, this.onReuse, super.key});

  final HistoryEntry entry;

  /// Loads this result's engine and parameters back into the form.
  final VoidCallback? onReuse;

  @override
  ConsumerState<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends ConsumerState<ResultCard> {
  bool _expanded = false;

  /// The record and its audio file go together and cannot come back.
  Future<void> _delete(bool active) async {
    final confirmed = await showFrostConfirm(
      context: context,
      title: t.history.deleteTitle,
      message: t.history.deleteMessage,
      confirmLabel: t.common.delete,
    );
    if (!confirmed || !mounted) return;
    if (active) await ref.read(playbackProvider.notifier).stop();
    try {
      await ref.read(historyProvider.notifier).delete(widget.entry.id);
      FrostToast.success(t.history.deleted);
    } catch (error) {
      FrostToast.error(t.history.deleteFailed(error: errorText(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final icons = FrostIconSet.of(context);
    final playback = ref.watch(playbackProvider);
    final active = playback.path == entry.audioPath;
    final playing = active && playback.playing;
    final metadata = decodeJson(entry.metadataJson);
    final seed = metadata['seed'];
    final summary = metadata['summary'];
    final warning = metadata['warning'];
    final source = entry.source == 'studio'
        ? null
        : historySources[entry.source] ?? entry.source;

    return _CardFrame(
      sound: Row(
        children: [
          FrostButton.iconFilled(
            icon: playing ? icons.pause : icons.play,
            label: playing ? t.common.pause : t.common.play,
            selected: playing,
            onPressed: () =>
                ref.read(playbackProvider.notifier).toggle(entry.audioPath),
          ),
          const SizedBox(width: FrostGap.group),
          Expanded(
            child: Waveform(
              path: entry.audioPath,
              progress: playback.progress,
              active: active,
            ),
          ),
          const SizedBox(width: FrostGap.group),
          _PlaybackTime(
            position: active && playback.position > Duration.zero
                ? playback.position.inMilliseconds / 1000
                : null,
            total: entry.durationSecs,
          ),
        ],
      ),
      text: entry.text,
      badges: [
        FrostBadge(label: entry.engineName),
        if (source != null)
          FrostBadge(label: source, tone: FrostBadgeTone.accent),
        if (warning is String && warning.isNotEmpty)
          FrostTooltip(
            message: t.history.warning,
            child: FrostBadge(
              label: t.history.warningShort,
              tone: FrostBadgeTone.caution,
            ),
          ),
      ],
      about: FrostText(
        [
          formatTime(entry.createdMs),
          t.history.elapsed(seconds: entry.elapsedSecs.toStringAsFixed(1)),
          if (seed != null) t.history.seed(seed: seed),
          if (summary is String && summary.isNotEmpty) summary,
        ].join(' · '),
        role: FrostTextRole.footnote,
        tone: FrostTextTone.tertiary,
        tabular: true,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        if (widget.onReuse case final onReuse?)
          FrostButton.plain(
            icon: AppIcons.reuse,
            label: t.history.reuse,
            size: FrostControlSize.compact,
            onPressed: onReuse,
          ),
        FrostButton.icon(
          icon: AppIcons.openFolder,
          label: t.history.openFolder,
          size: FrostControlSize.compact,
          onPressed: () => revealInExplorer(entry.audioPath),
        ),
        FrostButton.icon(
          icon: icons.delete,
          label: t.common.delete,
          role: FrostButtonRole.destructive,
          size: FrostControlSize.compact,
          onPressed: () => _delete(active),
        ),
        FrostMenuAnchor(
          entries: [
            FrostMenuAction(
              _expanded ? t.history.hideDetails : t.history.details,
              leading: FrostGlyph.icon(icons.info),
              onSelected: () => setState(() => _expanded = !_expanded),
            ),
            FrostMenuAction(
              t.history.saveRecording,
              leading: FrostGlyph.icon(AppIcons.saveRecording),
              onSelected: () => saveReference(context, ref, entry),
            ),
          ],
          builder: (context, focus, toggle) => FrostButton.icon(
            icon: icons.more,
            label: t.common.more,
            size: FrostControlSize.compact,
            onPressed: toggle,
          ),
        ),
      ],
      details: _expanded
          ? Padding(
              padding: const EdgeInsets.only(top: FrostGap.group),
              child: ResultDetails(entry: entry),
            )
          : null,
    );
  }
}
