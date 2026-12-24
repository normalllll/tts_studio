import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/steady.dart';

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

/// How something stands and what can be done about it. Every state fills the
/// same places.
class StatusStrip extends StatelessWidget {
  const StatusStrip({
    required this.leading,
    required this.title,
    required this.note,
    required this.reserve,
    this.noteLines = 1,
    this.actions,
    this.progress,
    super.key,
  });

  final Widget leading;

  /// One line each, with figures padded by [padFigures]; the note can have
  /// more.
  final String title, note;
  final int noteLines;
  final Widget? actions;

  /// The actions of every state.
  final List<Widget> reserve;

  /// From 0 to 1 while something is running.
  final double? progress;

  /// [child] in the middle of the title, or of the title and the first line of
  /// the note.
  static Widget _beside({required int lines, required Widget child}) => Stack(
    alignment: Alignment.center,
    children: [
      ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FrostText(' ', role: FrostTextRole.callout),
            if (lines > 1) const FigureText(' '),
          ],
        ),
      ),
      child,
    ],
  );

  @override
  Widget build(BuildContext context) => Panel(
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FrostGap.group,
            vertical: FrostGap.related,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final stacked = box.maxWidth < 560 * textScale(context);
              final text = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _beside(
                    lines: 1,
                    child: SizedBox(width: 20, child: Center(child: leading)),
                  ),
                  const SizedBox(width: FrostGap.related),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FrostTooltip(
                          message: plainFigures(title),
                          child: FrostText.rich(
                            FigureText.span(title),
                            role: FrostTextRole.callout,
                            weight: FrostTextWeight.semibold,
                            tabular: true,
                            semanticsLabel: plainFigures(title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        FrostTooltip(
                          message: plainFigures(note),
                          child: Steady(
                            alignment: AlignmentDirectional.topStart,
                            reserve: [
                              FigureText(
                                '\n' * (noteLines - 1),
                                maxLines: noteLines,
                              ),
                            ],
                            child: FigureText(note, maxLines: noteLines),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final buttons = Steady(
                alignment: AlignmentDirectional.centerEnd,
                reserve: reserve,
                child: actions,
              );
              return stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        text,
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: buttons,
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: FrostGap.group),
                        _beside(lines: 2, child: buttons),
                      ],
                    );
            },
          ),
        ),
        if (progress != null)
          Positioned(
            left: FrostGap.group,
            right: FrostGap.group,
            bottom: 1,
            child: FrostProgressBar(
              value: progress!,
              semanticLabel: plainFigures(title),
            ),
          ),
      ],
    ),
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
