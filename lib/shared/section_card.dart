import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';

/// A titled card on a page: the section header, an optional caution, then
/// the content on one module surface.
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

  /// A caution under the title, such as when edits take effect.
  final String? footnote;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FrostSectionHeader(title: title, trailing: trailing),
      if (footnote case final footnote?)
        Padding(
          padding: const EdgeInsets.only(bottom: FrostGap.related),
          child: FrostText(
            footnote,
            role: FrostTextRole.footnote,
            tone: FrostTextTone.caution,
          ),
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
