import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';

/// How much larger than usual text is drawn; rows and columns of fixed size
/// grow with it.
double textScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(13) / 13;

/// Seconds as shown beside a recording.
String seconds(double value, [int decimals = 1]) =>
    t.production.seconds(n: value.toStringAsFixed(decimals));

/// A position on the full track, given in seconds.
String clock(num value) {
  final total = value.round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

/// One flat panel of the dubbing page.
class Panel extends StatelessWidget {
  const Panel({required this.child, this.padding = EdgeInsets.zero, super.key});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => FrostSurface(
    role: FrostSurfaceRole.module,
    edge: FrostSurfaceEdge.none,
    elevated: false,
    borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
    child: Padding(padding: padding, child: child),
  );
}

/// The heading of a part of a panel, with a note beside it.
class PartTitle extends StatelessWidget {
  const PartTitle(this.title, {this.note, this.trailing, super.key});

  final String title;
  final String? note;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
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
            if (note != null) Note(note!),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// Small explanatory text.
class Note extends StatelessWidget {
  const Note(this.text, {this.tone = FrostTextTone.secondary, super.key});

  final String text;
  final FrostTextTone tone;

  @override
  Widget build(BuildContext context) =>
      FrostText(text, role: FrostTextRole.footnote, tone: tone, content: true);
}

/// Room for [lines] of a [Note], whether or not there is something to say.
class FixedLines extends StatelessWidget {
  const FixedLines(this.lines, {this.child, super.key});

  final int lines;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(child: Note('\n' * (lines - 1))),
      if (child != null) Positioned.fill(child: child!),
    ],
  );
}

/// Plays or pauses [path]. Unlike a listener of the whole playback state, it
/// is only rebuilt when this clip starts or stops.
class ClipButton extends ConsumerWidget {
  const ClipButton(this.path, {this.label, super.key});

  final String? path;
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    final playing =
        path != null &&
        ref.watch(playbackProvider.select((s) => s.playing && s.path == path));
    final icons = FrostIconSet.of(context);
    return FrostButton.icon(
      icon: playing ? icons.pause : icons.play,
      label: playing ? t.common.pause : label ?? t.production.listen,
      size: FrostControlSize.compact,
      onPressed: path == null
          ? null
          : () => ref.read(playbackProvider.notifier).toggle(path),
    );
  }
}

/// Plays the recording around one moment.
class MomentButton extends ConsumerWidget {
  const MomentButton(this.clip, {required this.label, super.key});

  final ReviewClip clip;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FrostButton(
    icon: FrostIconSet.of(context).play,
    label: label,
    size: FrostControlSize.small,
    tooltip: t.production.listenHere,
    onPressed: () => ref.read(playbackProvider.notifier).review([clip]),
  );
}
