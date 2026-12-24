// app-owned: setup progress, a row of numbered steps joined by lines
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';

/// Ordered setup steps; a done step shows a positive check, a pending one its
/// number. The line into a step turns positive when both ends are done.
class SetupSteps extends StatelessWidget {
  const SetupSteps({
    required this.steps,
    this.current,
    this.onSelected,
    super.key,
  });

  /// Each step's label and whether it is done.
  final List<(String, bool)> steps;

  /// The step on screen, drawn in the accent color while it is not done.
  final int? current;

  /// Shows a step; null for the ones that cannot be shown yet.
  final VoidCallback? Function(int index)? onSelected;

  static const _markSize = 22.0;
  static const _lineWidth = 2.0;
  static const _minLine = 12.0;

  @override
  Widget build(BuildContext context) {
    final tokens = FrostThemeTokens.of(context);
    final mark = FrostTypography.of(context)
        .style(FrostTextRole.footnote, tabular: true);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: FrostGap.related,
      children: [
        for (final (index, (label, done)) in steps.indexed) ...[
          if (index > 0)
            Container(
              width: FrostGap.section + _minLine,
              height: _lineWidth,
              margin: const EdgeInsets.symmetric(horizontal: FrostGap.related),
              color: done && steps[index - 1].$2
                  ? tokens.positiveInk
                  : tokens.separator,
            ),
          _step(
            index,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _markSize,
                  height: _markSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? tokens.positiveTint
                        : index == current
                        ? tokens.selectionFill
                        : tokens.fill,
                  ),
                  child: done
                      ? FrostIcon(
                          FrostIconSet.of(context).check,
                          size: FrostControlSize.small.iconSize,
                          color: tokens.positiveInk,
                        )
                      : Text(
                          '${index + 1}',
                          style: mark.copyWith(
                            color: index == current
                                ? tokens.selectionInk
                                : tokens.textSecondary,
                          ),
                        ),
                ),
                const SizedBox(width: FrostGap.related),
                Text(
                  label,
                  style: FrostTypography.of(context)
                      .style(FrostTextRole.callout)
                      .copyWith(
                        color: done || index == current
                            ? tokens.textPrimary
                            : tokens.textSecondary,
                      ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _step(int index, Widget child) {
    final onPressed = onSelected?.call(index);
    return onPressed == null
        ? child
        : FrostClickSurface(onPressed: onPressed, child: child);
  }
}
