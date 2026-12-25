import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/synthesis/logic.dart';

/// Where a dubbing project begins: paste a script or open an earlier one.
class StartView extends ConsumerStatefulWidget {
  const StartView({required this.dubbing, super.key});

  final Dubbing dubbing;

  @override
  ConsumerState<StartView> createState() => _StartViewState();
}

class _StartViewState extends ConsumerState<StartView> {
  static const _width = 760.0;
  Script? _last;
  var _looked = false;

  @override
  void initState() {
    super.initState();
    widget.dubbing.last().then((script) {
      if (mounted) {
        setState(() {
          _last = script;
          _looked = true;
        });
      }
    });
  }

  void _add(String text) {
    final input = widget.dubbing.plan.input;
    input.text = input.text.trim().isEmpty ? text : '${input.text}\n$text';
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final dubbing = widget.dubbing;
    final plan = dubbing.plan;
    final icons = FrostIconSet.of(context);
    final tokens = FrostThemeTokens.of(context);
    final last = _last;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FrostGap.panelInset,
        FrostGap.section,
        FrostGap.panelInset,
        FrostGap.section,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FrostText(
                l.startTitle,
                role: FrostTextRole.title2,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: FrostGap.group),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: FrostGap.group,
                runSpacing: FrostGap.related,
                children: [
                  for (final (i, (icon, label)) in [
                    (icons.textFormat, l.stepPaste),
                    (AppIcons.library, l.stepChoices),
                    (AppIcons.generate, l.stepGenerate),
                    (icons.play, l.stepListen),
                    (AppIcons.export, l.stepExport),
                  ].indexed)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (i > 0) ...[
                          SizedBox(
                            width: FrostGap.group,
                            child: ColoredBox(
                              color: tokens.line,
                              child: const SizedBox(height: 1),
                            ),
                          ),
                          const SizedBox(width: FrostGap.group),
                        ],
                        FrostIcon(icon, size: 18, color: tokens.textSecondary),
                        const SizedBox(width: FrostGap.related),
                        Flexible(
                          child: FrostText(
                            label,
                            tone: FrostTextTone.secondary,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: FrostGap.section),
              FrostHiddenFieldLabels(
                child: FrostTextField(
                  controller: plan.input,
                  label: l.script,
                  placeholder: l.placeholder,
                  autofocus: true,
                  minLines: 10,
                  maxLines: 10,
                ),
              ),
              const SizedBox(height: FrostGap.panelInset),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: FrostGap.related,
                runSpacing: FrostGap.related,
                children: [
                  FrostWrap(
                    children: [
                      FrostButton(
                        icon: icons.textFormat,
                        label: l.importText,
                        size: FrostControlSize.compact,
                        onPressed: () => attempt(() async {
                          final text = await importText();
                          if (text != null) _add(text);
                        }),
                      ),
                      FrostButton(
                        icon: AppIcons.generate,
                        label: l.useSynthesisText,
                        size: FrostControlSize.compact,
                        onPressed: () {
                          final text = ref.read(draftProvider).text;
                          if (text.trim().isEmpty) {
                            FrostToast.warning(l.noSynthesisText);
                          } else {
                            _add(text);
                          }
                        },
                      ),
                    ],
                  ),
                  ValueListenableBuilder(
                    valueListenable: plan.input,
                    builder: (context, value, _) => FrostButton.prominent(
                      label: l.toPreview,
                      size: FrostControlSize.compact,
                      onPressed: value.text.trim().isEmpty
                          ? null
                          : () => dubbing.openScript(append: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FrostGap.section + FrostGap.related),
              Panel(
                padding: const EdgeInsets.all(FrostGap.panelInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PartTitle(
                      l.resume,
                      trailing: FrostButton.plain(
                        icon: icons.folder,
                        label: l.open,
                        size: FrostControlSize.compact,
                        onPressed: () => openProject(context, dubbing),
                      ),
                    ),
                    const SizedBox(height: FrostGap.related),
                    Row(
                      children: [
                        FrostIcon(AppIcons.production, size: 20),
                        const SizedBox(width: FrostGap.group),
                        Expanded(
                          child: Steady(
                            reserve: const [
                              Column(
                                children: [
                                  FrostText(' ', role: FrostTextRole.callout),
                                  FigureText(' '),
                                ],
                              ),
                            ],
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FrostText(
                                  last?.title ?? (_looked ? l.noRecent : ''),
                                  role: FrostTextRole.callout,
                                  weight: last == null
                                      ? null
                                      : FrostTextWeight.semibold,
                                  tone: last == null
                                      ? FrostTextTone.secondary
                                      : null,
                                  content: true,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (last != null)
                                  FigureText(
                                    l.lastOpened(
                                      n: last.lines.length,
                                      done: last.lines
                                          .where((line) => line.done)
                                          .length,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: FrostGap.group),
                        FrostButton(
                          label: l.continueProject,
                          size: FrostControlSize.compact,
                          onPressed: last == null
                              ? null
                              : () => openLast(context, dubbing),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
