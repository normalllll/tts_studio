import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/intl/translations.g.dart';

/// Shows [child] in the space of the largest of [child] and [reserve], so
/// what is beside it stays in place while the state it shows changes.
class Steady extends StatelessWidget {
  const Steady({
    required this.reserve,
    this.child,
    this.alignment = AlignmentDirectional.centerStart,
    super.key,
  });

  /// The other states [child] can be in; never seen, focused or read out.
  final List<Widget> reserve;
  final Widget? child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: alignment,
    children: [
      for (final widget in reserve) ExcludeFocus(child: _Room(widget)),
      ?child,
    ],
  );
}

/// Takes the space of its child without showing it anywhere.
class _Room extends SingleChildRenderObjectWidget {
  const _Room(Widget child) : super(child: child);

  @override
  SingleChildRenderObjectElement createElement() => _RoomElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRoom();
}

class _RoomElement extends SingleChildRenderObjectElement {
  _RoomElement(_Room super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}
}

class _RenderRoom extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {}

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}

/// The label of a button that says something else in another state; the
/// button keeps the width of the longest. Counts can be padded, see
/// [padCount].
class SteadyLabel extends StatelessWidget {
  const SteadyLabel(
    this.label, {
    this.others = const [],
    this.alignment = Alignment.center,
    this.weight,
    super.key,
  });

  final String label;
  final List<String> others;

  /// For a button that is the main one only at times: set, the words are as
  /// wide in both.
  final FontWeight? weight;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => Steady(
    alignment: alignment,
    reserve: [
      for (final other in others)
        if (other != label) _text(other),
    ],
    child: _text(label),
  );

  Widget _text(String text) => Text.rich(
    TextSpan(
      style: TextStyle(fontWeight: weight),
      children: _figureSpans(text),
    ),
    maxLines: 1,
    softWrap: false,
    semanticsLabel: plainFigures(text),
  );
}

const _pad = '\u{E000}';

/// [value] with room for [digits] figures before it. Only [FigureText] draws
/// the room; elsewhere the text shows as it is through [plainFigures].
String padFigures(Object value, int digits) {
  final text = '$value';
  return '${_pad * (digits - text.length).clamp(0, digits)}$text';
}

/// [text], which counts [n], with room for counts up to [max].
String padCount(String text, int n, int max) =>
    text.replaceFirst('$n', padFigures(n, figures(max)));

/// [label] with [n] behind it, for controls that draw plain text only: figure
/// spaces keep the place of the figures up to [max].
String countLabel(String label, int n, int max) =>
    '$label ${'\u2007' * (figures(max) - figures(n)).clamp(0, 9)}$n';

/// How many figures [value] has.
int figures(int value) => '$value'.length;

String plainFigures(String text) => text.replaceAll(_pad, '');

/// Progress text: a changed figure replaces the last one at once, and the
/// words around figures from [padFigures] stay in place.
class FigureText extends StatelessWidget {
  const FigureText(
    this.text, {
    this.role = FrostTextRole.footnote,
    this.tone = FrostTextTone.secondary,
    this.textAlign,
    this.maxLines = 1,
    super.key,
  });

  final String text;
  final FrostTextRole role;
  final FrostTextTone? tone;
  final TextAlign? textAlign;
  final int? maxLines;

  /// [text] as a span for texts of another style.
  static TextSpan span(String text) => TextSpan(children: _figureSpans(text));

  @override
  Widget build(BuildContext context) => FrostText.rich(
    span(text),
    role: role,
    tone: tone,
    tabular: true,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    semanticsLabel: plainFigures(text),
  );
}

List<InlineSpan> _figureSpans(String text) => [
  for (final match in RegExp('$_pad+|[^$_pad]+').allMatches(text))
    match[0]!.startsWith(_pad)
        // The figures of a font share one width; the font has no blank of
        // that width.
        ? TextSpan(
            text: '0' * match[0]!.length,
            style: const TextStyle(color: Color(0x00000000)),
          )
        : TextSpan(text: match[0]),
];

/// Shows a problem over the bottom of a page instead of pushing its content
/// down. The user can put it away; it comes back when [id] changes.
class NoticeHost extends StatefulWidget {
  const NoticeHost({
    required this.child,
    this.id,
    this.notice,
    this.onDismiss,
    super.key,
  });

  final Widget child;

  /// What the notice is about, null when there is nothing to say.
  final Object? id;
  final Widget? notice;

  /// Also called when the user puts the notice away.
  final VoidCallback? onDismiss;

  @override
  State<NoticeHost> createState() => _NoticeHostState();
}

class _NoticeHostState extends State<NoticeHost> {
  static const _maxWidth = 640.0;
  Object? _dismissed;

  @override
  void didUpdateWidget(NoticeHost old) {
    super.didUpdateWidget(old);
    if (widget.id != old.id) _dismissed = null;
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final notice = id == null || id == _dismissed ? null : widget.notice;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (notice != null)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(FrostGap.panelInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _maxWidth,
                      maxHeight: constraints.maxHeight / 2,
                    ),
                    child: FrostSurface(
                      key: const ValueKey('notice'),
                      role: FrostSurfaceRole.overlay,
                      borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(FrostGap.group),
                              child: notice,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(
                              top: FrostGap.group,
                              right: FrostGap.related,
                            ),
                            child: FrostButton.icon(
                              key: const ValueKey('dismiss-notice'),
                              icon: FrostIconSet.of(context).close,
                              label: t.frost.close,
                              size: FrostControlSize.compact,
                              onPressed: () {
                                setState(() => _dismissed = id);
                                widget.onDismiss?.call();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
