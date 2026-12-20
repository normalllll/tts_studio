import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/history/reference.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;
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

/// One generated clip: play and seek, its text, where it came from, and the
/// actions on it. The parameters it was made with expand below.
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

  static Object? _decode(String json) {
    try {
      return jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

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
    final metadata = jsonObject(_decode(entry.metadataJson))..remove('_codec');
    final seed = metadata['seed'];
    final summary = metadata['summary'];
    final warning = metadata['warning'];
    final source = entry.source == 'studio'
        ? null
        : historySources[entry.source] ?? entry.source;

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
            Row(
              children: [
                FrostButton.iconFilled(
                  icon: playing ? icons.pause : icons.play,
                  label: playing ? t.common.pause : t.common.play,
                  selected: playing,
                  onPressed: () => ref
                      .read(playbackProvider.notifier)
                      .toggle(entry.audioPath),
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
            const SizedBox(height: FrostGap.group),
            FrostText(
              entry.text,
              content: true,
              maxLines: _expanded ? null : 2,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (warning is String && warning.isNotEmpty) ...[
              const SizedBox(height: FrostGap.inline),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FrostIcon(
                    AppIcons.warning,
                    size: FrostControlSize.small.iconSize,
                    color: FrostThemeTokens.of(context).cautionInk,
                  ),
                  const SizedBox(width: FrostGap.inline),
                  Expanded(
                    child: FrostText(
                      warning,
                      role: FrostTextRole.footnote,
                      tone: FrostTextTone.caution,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: FrostGap.related),
            Row(
              children: [
                // Badges and metadata wrap under each other in a narrow
                // card; the actions keep their place at the end.
                Expanded(
                  child: FrostWrap(
                    children: [
                      FrostBadge(label: entry.engineName),
                      if (source != null)
                        FrostBadge(label: source, tone: FrostBadgeTone.accent),
                      FrostText(
                        [
                          formatTime(entry.createdMs),
                          t.history.elapsed(
                            seconds: entry.elapsedSecs.toStringAsFixed(1),
                          ),
                          if (seed != null) t.history.seed(seed: seed),
                          if (summary is String && summary.isNotEmpty) summary,
                        ].join(' · '),
                        role: FrostTextRole.footnote,
                        tone: FrostTextTone.tertiary,
                        tabular: true,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: FrostGap.related),
                FrostButton.icon(
                  icon: AppIcons.code,
                  label: _expanded
                      ? t.history.hideParams
                      : t.history.showParams,
                  selected: _expanded,
                  size: FrostControlSize.compact,
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
                FrostButton.icon(
                  icon: AppIcons.presets,
                  label: t.production.reference,
                  size: FrostControlSize.compact,
                  onPressed: () => saveReference(context, ref, entry),
                ),
                if (widget.onReuse case final onReuse?)
                  FrostButton.icon(
                    icon: AppIcons.reuse,
                    label: t.history.reuse,
                    size: FrostControlSize.compact,
                    onPressed: onReuse,
                  ),
                FrostButton.icon(
                  icon: icons.folder,
                  label: t.frost.showInFolder,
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
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: FrostGap.group),
              FrostCodeBlock(
                text: const JsonEncoder.withIndent('  ')
                    .convert(jsonObject(_decode(entry.paramsJson))),
                wrap: FrostCodeWrap.anywhere,
              ),
              if (metadata.isNotEmpty) ...[
                const SizedBox(height: FrostGap.group),
                FrostKeyValueList(
                  entries: [
                    for (final MapEntry(:key, :value) in metadata.entries)
                      FrostKeyValue(
                        label: key,
                        value: value is String ? value : jsonEncode(value),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
