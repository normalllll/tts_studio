import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';

/// The part of a recording to use, in seconds typed by the user.
class RangeDraft {
  RangeDraft(this.length, {double? end})
    : _end = TextEditingController(text: _text(end ?? length));

  final double length;
  final _start = TextEditingController(text: '0');
  final TextEditingController _end;

  static String _text(double seconds) =>
      seconds.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

  /// Null while the times do not make a range inside the recording. An end at
  /// the end of the recording is left out.
  ({double start, double? end})? get value {
    final start = double.tryParse(_start.text.trim());
    final end = double.tryParse(_end.text.trim());
    if (start == null || end == null) return null;
    if (start < 0 || start >= end || end > length + .001) return null;
    return (start: start, end: end >= length - .001 ? null : end);
  }

  /// The chosen range; throws a message for the user when there is none.
  ({double start, double? end}) get required =>
      value ?? (throw UserMessage(t.production.badRange));

  void dispose() {
    _start.dispose();
    _end.dispose();
  }
}

/// The start and end of [draft], how much that is, and a button that plays it.
class RangeFields extends ConsumerStatefulWidget {
  const RangeFields({required this.path, required this.draft, super.key});

  final String path;
  final RangeDraft draft;

  @override
  ConsumerState<RangeFields> createState() => _RangeFieldsState();
}

class _RangeFieldsState extends ConsumerState<RangeFields> {
  void _play({required bool playing}) {
    final player = ref.read(playbackProvider.notifier);
    final range = widget.draft.value;
    if (playing) {
      player.stop();
    } else if (range != null) {
      Duration at(double seconds) =>
          Duration(milliseconds: (seconds * 1000).round());
      player.review([
        (
          path: widget.path,
          label: widget.path,
          start: at(range.start),
          end: range.end == null ? null : at(range.end!),
        ),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final range = draft.value;
    final playback = ref.watch(playbackProvider);
    final playing = playback.playing && playback.path == widget.path;
    Widget field(TextEditingController controller, String label) => Expanded(
      child: FrostTextField(
        controller: controller,
        label: label,
        onChanged: (_) => setState(() {}),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            field(draft._start, t.production.start),
            const SizedBox(width: FrostGap.group),
            field(draft._end, t.production.end),
            const SizedBox(width: FrostGap.related),
            FrostButton.outlined(
              label: playing ? t.common.stop : t.params.preview,
              labelWidget: SteadyLabel(
                playing ? t.common.stop : t.params.preview,
                others: [t.common.stop, t.params.preview],
              ),
              icon: playing
                  ? FrostIconSet.of(context).pause
                  : FrostIconSet.of(context).play,
              onPressed: range == null && !playing
                  ? null
                  : () => _play(playing: playing),
            ),
          ],
        ),
        const SizedBox(height: FrostGap.inline),
        FrostText(
          range == null
              ? t.production.badRange
              : t.library.selectedLength(
                  seconds: ((range.end ?? draft.length) - range.start)
                      .toStringAsFixed(1),
                ),
          role: FrostTextRole.footnote,
          tone: range == null
              ? FrostTextTone.negative
              : FrostTextTone.secondary,
          tabular: true,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
