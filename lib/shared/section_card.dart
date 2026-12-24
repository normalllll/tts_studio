import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';

/// A titled card on a page: the section header with an optional caution at its
/// end, then the content on one module surface.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.title,
    required this.child,
    this.footnote,
    this.trailing = const [],
    super.key,
  });

  final String title;
  final Widget child;

  /// A caution beside the title, such as when edits take effect; for cards
  /// without anything else there.
  final String? footnote;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The footnote lies in the room beside the title, so the header keeps
      // its height when one appears.
      Stack(
        children: [
          FrostSectionHeader(title: title, trailing: trailing),
          if (footnote case final footnote?)
            Positioned.fill(
              child: FractionallySizedBox(
                widthFactor: .6,
                alignment: AlignmentDirectional.centerEnd,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FrostTooltip(
                    message: footnote,
                    child: FrostText(
                      footnote,
                      role: FrostTextRole.footnote,
                      tone: FrostTextTone.caution,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      FrostSurface(
        role: FrostSurfaceRole.module,
        edge: FrostSurfaceEdge.none,
        elevated: false,
        borderRadius: FrostRadius.borderRadius(FrostRadius.xl),
        child: Padding(
          padding: const EdgeInsets.all(FrostGap.panelInset),
          child: child,
        ),
      ),
    ],
  );
}
