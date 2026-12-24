import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/shared/steady.dart';

/// Choices as cards. The place of the check is always kept free: the one of
/// `FrostPicker.cards` only appears on the chosen card and rewraps its title.
class ChoiceCards<T> extends StatelessWidget {
  const ChoiceCards({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.otherLabels = const [],
    super.key,
  });

  final String label;
  final T? value;
  final List<FrostPickerOption<T>> options;
  final ValueChanged<T> onChanged;

  /// Labels the options have at other times; the cards keep room for them.
  final List<String> otherLabels;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: LayoutBuilder(
      builder: (context, space) {
        const gap = FrostGap.related;
        // Larger text gets fewer, wider cards.
        final width = MediaQuery.textScalerOf(context).scale(150);
        final columns = max(1, (space.maxWidth + gap) ~/ (width + gap));
        return Column(
          children: [
            for (var at = 0; at < options.length; at += columns) ...[
              if (at > 0) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = at; i < at + columns; i++) ...[
                      if (i > at) const SizedBox(width: gap),
                      Expanded(
                        child: i < options.length
                            ? _card(context, options[i])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _card(BuildContext context, FrostPickerOption<T> option) {
    final tokens = FrostThemeTokens.of(context);
    final chosen = option.value == value;
    void choose() => onChanged(option.value);
    Widget title(String label) => FrostText(
      label,
      role: FrostTextRole.headline,
      tone: chosen ? FrostTextTone.accent : null,
    );
    return Semantics(
      label: option.label,
      value: option.subtitle,
      checked: chosen,
      inMutuallyExclusiveGroup: true,
      onTap: choose,
      excludeSemantics: true,
      child: FrostClickSurface(
        onPressed: choose,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: chosen ? tokens.selectionFill : tokens.fillSubtle,
            border: Border.all(
              color: chosen ? tokens.selectionLine : tokens.separator,
            ),
            borderRadius: FrostRadius.borderRadius(FrostRadius.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(FrostGap.group),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Steady(
                        alignment: AlignmentDirectional.topStart,
                        reserve: [
                          for (final other in otherLabels) title(other),
                        ],
                        child: title(option.label),
                      ),
                    ),
                    const SizedBox(width: FrostGap.inline),
                    Visibility.maintain(
                      visible: chosen,
                      child: FrostIcon(
                        FrostIconSet.of(context).check,
                        size: 16,
                        color: tokens.selectionInk,
                      ),
                    ),
                  ],
                ),
                if (option.subtitle case final note?) ...[
                  const SizedBox(height: FrostGap.inline),
                  FrostText(
                    note,
                    role: FrostTextRole.footnote,
                    tone: FrostTextTone.secondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
