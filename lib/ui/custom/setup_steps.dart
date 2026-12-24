// app-owned: setup progress, a row of numbered steps joined by lines
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/shared/steady.dart';

/// A step, whether it is done, and what was chosen in it.
class SetupStep {
  const SetupStep({
    required this.label,
    required this.done,
    this.value,
    this.values = const [],
  });

  final String label;
  final bool done;

  /// Null in a row of steps where nothing is chosen.
  final String? value;

  /// Every [value] there can be, which then shows in full and always has room.
  /// Without them it has one line.
  final List<String> values;
}

/// Ordered setup steps in columns of the same size; a done step shows a
/// positive check, a pending one its number. What was chosen has a line of its
/// own under the label, so nothing moves when it appears.
class SetupSteps extends StatelessWidget {
  const SetupSteps({
    required this.steps,
    this.current,
    this.onSelected,
    super.key,
  });

  final List<SetupStep> steps;

  /// The step on screen, drawn in the accent color while it is not done.
  final int? current;

  /// Shows a step; null for the ones that cannot be shown yet.
  final VoidCallback? Function(int index)? onSelected;

  static const _markSize = 22.0;

  @override
  Widget build(BuildContext context) {
    final tokens = FrostThemeTokens.of(context);
    final mark = FrostTypography.of(context)
        .style(FrostTextRole.footnote, tabular: true);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, step) in steps.indexed) ...[
            if (index > 0) const SizedBox(width: FrostGap.group),
            Expanded(child: _step(context, tokens, mark, index, step)),
          ],
        ],
      ),
    );
  }

  Widget _step(
    BuildContext context,
    FrostThemeTokens tokens,
    TextStyle mark,
    int index,
    SetupStep step,
  ) {
    final shown = index == current;
    final value = step.value ?? '';
    final onPressed = onSelected?.call(index);
    final lines = step.values.isEmpty ? 1 : null;
    Widget chosen(String value) => FrostText(
      value,
      role: FrostTextRole.footnote,
      tone: FrostTextTone.secondary,
      maxLines: lines,
      overflow: lines == null ? null : TextOverflow.ellipsis,
    );
    final cell = Row(
      // The value below the name comes later.
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: _markSize,
          height: _markSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: step.done
                ? tokens.positiveTint
                : shown
                ? tokens.selectionFill
                : tokens.fill,
          ),
          child: step.done
              ? FrostIcon(
                  FrostIconSet.of(context).check,
                  size: FrostControlSize.small.iconSize,
                  color: tokens.positiveInk,
                )
              : Text(
                  '${index + 1}',
                  textScaler: TextScaler.noScaling,
                  style: mark.copyWith(
                    color: shown ? tokens.selectionInk : tokens.textSecondary,
                  ),
                ),
        ),
        const SizedBox(width: FrostGap.related),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FrostText(
                step.label,
                role: FrostTextRole.callout,
                tone: step.done || shown
                    ? FrostTextTone.primary
                    : FrostTextTone.secondary,
              ),
              if (steps.any((step) => step.value != null))
                Steady(
                  alignment: AlignmentDirectional.topStart,
                  reserve: [for (final value in step.values) chosen(value)],
                  child: chosen(value.isEmpty ? ' ' : value),
                ),
            ],
          ),
        ),
      ],
    );
    return Semantics(
      selected: shown,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: shown ? tokens.selectionFill : tokens.fill,
          borderRadius: FrostRadius.borderRadius(FrostRadius.lg),
        ),
        child: FrostClickSurface(
          onPressed: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(FrostGap.related),
            child: value.isEmpty
                ? cell
                : FrostTooltip(message: '${step.label}: $value', child: cell),
          ),
        ),
      ),
    );
  }
}
