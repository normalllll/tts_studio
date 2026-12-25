import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/choice_menu.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/shared/steady.dart';

/// The choices of the roles above, the script below on one side and the segments
/// it makes on the other, before any segment exists.
class ScriptView extends ConsumerWidget {
  const ScriptView({required this.dubbing, super.key});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The choices offered and the synthesis page's own follow the engines.
    ref.watch(choiceLibraryProvider);
    return ListenableBuilder(
      listenable: dubbing.plan,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final scale = textScale(context);
          final stacked = box.maxWidth < 720 * scale;
          final script = _ScriptPanel(dubbing: dubbing);
          final preview = _PreviewPanel(plan: dubbing.plan);
          // Above the rest, so the choice menus have room to open downwards. Its
          // height does not follow the roles, which come and go while typing.
          final roles = SizedBox(
            height: min(box.maxHeight * .4, 168 * scale),
            child: _RolesPanel(dubbing: dubbing),
          );
          const gap = SizedBox.square(dimension: FrostGap.group);
          final body = stacked
              ? ListView(
                  children: [
                    roles,
                    gap,
                    SizedBox(height: 240 * scale, child: script),
                    gap,
                    SizedBox(height: 340 * scale, child: preview),
                  ],
                )
              : Column(
                  children: [
                    roles,
                    gap,
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 4, child: script),
                          gap,
                          Expanded(flex: 5, child: preview),
                        ],
                      ),
                    ),
                  ],
                );
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              FrostGap.panelInset,
              0,
              FrostGap.panelInset,
              FrostGap.panelInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(dubbing: dubbing),
                gap,
                Expanded(child: body),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final plan = dubbing.plan;
    final appending = dubbing.appending;
    void leave() =>
        dubbing.show(appending ? DubbingView.project : DubbingView.start);
    final n = plan.units.length;
    final create = appending ? l.appendCount(n: n) : l.create(n: n);
    final title = Row(
      children: [
        FrostButton.plain(
          icon: FrostIconSet.of(context).back,
          label: l.back,
          size: FrostControlSize.compact,
          onPressed: leave,
        ),
        const SizedBox(width: FrostGap.group),
        Flexible(
          child: FrostText(
            appending ? l.append : l.newTitle,
            role: FrostTextRole.headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: FrostGap.group),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: appending
                ? Note(dubbing.project!.title)
                : plan.units.isEmpty
                ? null
                : _Place(dubbing: dubbing),
          ),
        ),
      ],
    );
    final buttons = FrostWrap(
      children: [
        FrostButton.quiet(
          label: l.discard,
          size: FrostControlSize.compact,
          onPressed: () {
            final text = plan.input.text;
            final choices = {...plan.choices};
            final (name, folder) = (plan.name, plan.folder);
            plan.clear();
            leave();
            if (text.trim().isEmpty) return;
            FrostToast.actionableInfo(
              l.discarded,
              actionLabel: t.common.undo,
              onAction: () {
                plan
                  ..input.text = text
                  ..update(() {
                    plan
                      ..choices.addAll(choices)
                      ..name = name
                      ..folder = folder;
                  });
                dubbing.openScript(append: appending);
              },
            );
          },
        ),
        FrostButton.prominent(
          icon: FrostIconSet.of(context).check,
          label: create,
          labelWidget: SteadyLabel(
            create,
            others: [appending ? l.appendCount(n: 999) : l.create(n: 999)],
            alignment: AlignmentDirectional.centerStart,
          ),
          size: FrostControlSize.compact,
          onPressed: plan.units.isEmpty || dubbing.busy
              ? null
              : () => attempt(dubbing.create),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 640 * textScale(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: FrostGap.related),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: buttons,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: FrostGap.group),
                buttons,
              ],
            ),
    );
  }
}

/// The new project's name and folder, taken from the first line until the
/// user changes them.
class _Place extends StatelessWidget {
  const _Place({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context) {
    final plan = dubbing.plan;
    final name = plan.name ?? plan.suggestedName;
    return FrostTooltip(
      message: p.join(plan.folder ?? dubbing.projectsFolder, name),
      child: FrostButton.link(
        label: name,
        size: FrostControlSize.compact,
        onPressed: () => _edit(context, name),
      ),
    );
  }

  Future<void> _edit(BuildContext context, String current) async {
    final l = t.production;
    final plan = dubbing.plan;
    final name = TextEditingController(text: current);
    var folder = plan.folder;
    await showFrostFormDialog(
      context: context,
      title: l.nameAndPlace,
      submitLabel: t.common.apply,
      sections: [
        FrostFormSection(
          children: [
            FrostTextField(
              controller: name,
              label: l.projectName,
              autofocus: true,
            ),
            StatefulBuilder(
              builder: (context, update) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PartTitle(l.saveTo),
                  Note(folder ?? dubbing.projectsFolder),
                  const SizedBox(height: FrostGap.related),
                  FrostWrap(
                    children: [
                      FrostButton(
                        icon: FrostIconSet.of(context).folder,
                        label: l.changeLocation,
                        size: FrostControlSize.compact,
                        onPressed: () => attempt(() async {
                          final chosen = await FilePicker.pickDirectory(
                            dialogTitle: l.saveTo,
                          );
                          if (chosen != null) {
                            update(() => folder = chosen.toFilePath());
                          }
                        }),
                      ),
                      if (folder != null)
                        FrostButton.quiet(
                          label: l.defaultPlace,
                          size: FrostControlSize.compact,
                          onPressed: () => update(() => folder = null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
      onSubmit: () {
        final text = name.text.trim();
        plan.update(() {
          plan
            ..name = text.isEmpty || text == plan.suggestedName ? null : text
            ..folder = folder;
        });
        return true;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => name.dispose());
  }
}

class _ScriptPanel extends StatelessWidget {
  const _ScriptPanel({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final input = dubbing.plan.input;
    return Panel(
      padding: const EdgeInsets.all(FrostGap.panelInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PartTitle(
            l.script,
            trailing: FrostButton.plain(
              icon: FrostIconSet.of(context).textFormat,
              label: l.importText,
              size: FrostControlSize.compact,
              onPressed: () => attempt(() async {
                final text = await importText();
                if (text == null) return;
                input.text = input.text.trim().isEmpty
                    ? text
                    : '${input.text}\n$text';
              }),
            ),
          ),
          const SizedBox(height: FrostGap.related),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                // The field takes whole lines of the height it has.
                final line = MediaQuery.textScalerOf(context).scale(13 * 1.45);
                final lines = max(2, ((box.maxHeight - 24) / line).floor());
                return FrostHiddenFieldLabels(
                  child: FrostTextField(
                    controller: input,
                    label: l.script,
                    placeholder: l.placeholder,
                    minLines: lines,
                    maxLines: lines,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.plan});

  final ScriptPlan plan;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final scale = textScale(context);
    final units = plan.units;
    return Panel(
      padding: const EdgeInsets.fromLTRB(
        FrostGap.panelInset,
        FrostGap.panelInset,
        FrostGap.panelInset,
        FrostGap.related,
      ),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PartTitle(l.splitInto(n: units.length)),
                const SizedBox(height: FrostGap.group),
                Wrap(
                  spacing: FrostGap.group,
                  runSpacing: FrostGap.related,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Option(
                      label: l.labels,
                      value: plan.labels,
                      onChanged: (v) => plan.update(() => plan.labels = v),
                    ),
                    _Option(
                      label: l.breakLines,
                      value: plan.keepLines,
                      onChanged: (v) => plan.update(() => plan.keepLines = v),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FrostText(l.limit),
                        const SizedBox(width: FrostGap.related),
                        SizedBox(
                          width: 150 * scale,
                          child: FrostHiddenFieldLabels(
                            child: FrostNumberField(
                              label: l.limit,
                              value: plan.limit,
                              min: 20,
                              max: 400,
                              step: 10,
                              unit: l.chars,
                              size: FrostControlSize.compact,
                              onChanged: (v) =>
                                  plan.update(() => plan.limit = v.round()),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: 240 * scale,
                      child: FrostHiddenFieldLabels(
                        child: FrostPicker<bool>.segmented(
                          label: l.splitInto(n: units.length),
                          size: FrostControlSize.compact,
                          value: plan.group,
                          options: [
                            FrostPickerOption(value: true, label: l.group),
                            FrostPickerOption(value: false, label: l.single),
                          ],
                          onChanged: (v) => plan.update(() => plan.group = v),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FrostGap.group),
                const FrostDivider(),
                if (units.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: FrostGap.section,
                    ),
                    child: Center(child: Note(l.previewEmpty)),
                  ),
              ],
            ),
          ),
          SliverList.separated(
            itemCount: units.length,
            separatorBuilder: (_, _) => const FrostDivider(),
            itemBuilder: (context, i) {
              final unit = units[i];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: FrostGap.related),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 28 * scale,
                      child: FrostText(
                        '${i + 1}',
                        role: FrostTextRole.footnote,
                        tone: FrostTextTone.secondary,
                        tabular: true,
                        textAlign: TextAlign.end,
                      ),
                    ),
                    const SizedBox(width: FrostGap.group),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: 32 * scale,
                        maxWidth: 88 * scale,
                      ),
                      child: FrostTooltip(
                        message: plan.roleOf(unit),
                        child: FrostText(
                          plan.roleOf(unit),
                          tone: FrostTextTone.secondary,
                          content: true,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: FrostGap.group),
                    Expanded(
                      child: FrostText.rich(
                        TextSpan(
                          children: [
                            for (final (j, caption)
                                in unit.captions.indexed) ...[
                              if (j > 0)
                                const FrostToneSpan(
                                  '  /  ',
                                  tone: FrostTextTone.accent,
                                ),
                              TextSpan(text: caption.trim()),
                            ],
                          ],
                        ),
                        content: true,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A check box with its label beside it, as wide as they are.
class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => onChanged(!value),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FrostCheckbox(
          value: value,
          semanticLabel: label,
          onChanged: (v) => onChanged(v ?? false),
        ),
        Flexible(child: ExcludeSemantics(child: FrostText(label))),
      ],
    ),
  );
}

class _RolesPanel extends ConsumerWidget {
  const _RolesPanel({required this.dubbing});

  final Dubbing dubbing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.production;
    final plan = dubbing.plan;
    final library = ref.watch(choiceLibraryProvider);
    final scale = textScale(context);
    final roles = plan.roles;
    final hint = Note(dubbing.appending ? l.rolesHintAppend : l.rolesHint);
    // Nothing is left to say it about once every role has its own choice.
    final chosen =
        roles.isNotEmpty && roles.keys.every(plan.choices.containsKey);
    return Panel(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FrostGap.panelInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: FrostGap.group,
              runSpacing: FrostGap.related,
              children: [
                Wrap(
                  spacing: FrostGap.related,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FrostText(
                      l.roles,
                      role: FrostTextRole.callout,
                      weight: FrostTextWeight.semibold,
                    ),
                    Steady(reserve: [hint], child: chosen ? null : hint),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: FrostText(l.narratorField)),
                    const SizedBox(width: FrostGap.related),
                    SizedBox(
                      width: 124 * scale,
                      child: FrostHiddenFieldLabels(
                        child: SyncedTextField(
                          label: l.narratorField,
                          value: plan.narrator,
                          placeholder: l.narrator,
                          onChanged: (v) =>
                              plan.update(() => plan.narrator = v),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: FrostGap.group),
            LayoutBuilder(
              builder: (context, box) {
                final columns = max(1, (box.maxWidth / (320 * scale)).floor());
                final width =
                    (box.maxWidth - FrostGap.section * (columns - 1)) / columns;
                return Wrap(
                  spacing: FrostGap.section,
                  runSpacing: FrostGap.inline,
                  children: [
                    for (final MapEntry(key: role, value: count)
                        in roles.entries)
                      SizedBox(
                        width: width,
                        child: _RoleChoice(
                          role: role,
                          count: count,
                          choice: dubbing.planChoice(role),
                          library: library,
                          onChosen: (choice) =>
                              plan.update(() => plan.choices[role] = choice),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleChoice extends StatelessWidget {
  const _RoleChoice({
    required this.role,
    required this.count,
    required this.choice,
    required this.library,
    required this.onChosen,
  });

  final String role;
  final int count;
  final SpeechChoice? choice;
  final ChoiceLibrary library;
  final ValueChanged<SpeechChoice> onChosen;

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final scale = textScale(context);
    final choice = this.choice;
    final problem = choice == null
        ? t.synthesis.engineNotReady
        : choice.problem(library.forms[choice.engine]);
    final name = choice == null
        ? t.synthesis.noEngines
        : library.shown(choice.engine, choice.label);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 96 * scale),
              child: FrostTooltip(
                message: role,
                child: FrostText(
                  role,
                  role: FrostTextRole.callout,
                  weight: FrostTextWeight.semibold,
                  content: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: FrostGap.related),
            FigureText(padCount(l.countSegments(n: count), count, 99)),
            FrostTooltip(
              message: choice?.preview == null ? l.noPreview : l.listenChoice,
              child: ClipButton(choice?.preview, label: l.listenChoice),
            ),
            const SizedBox(width: FrostGap.inline),
            Expanded(
              child: ChoiceMenu(
                title: l.choiceFor(role: role),
                current: choice,
                onChosen: onChosen,
                builder: (context, focus, toggle) => FrostButton.outlined(
                  label: name,
                  // One line, however long the name.
                  labelWidget: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  chevron: FrostButtonChevron.down,
                  size: FrostControlSize.compact,
                  fillsWidth: true,
                  tooltip: choice == null
                      ? null
                      : '${library.shown(choice.engine, choice.label)}'
                            ' · ${library.engineName(choice.engine)}',
                  onPressed: toggle,
                ),
              ),
            ),
          ],
        ),
        FixedLines(
          1,
          child: problem == null
              ? null
              : FrostTooltip(
                  message: l.choiceProblem(role: role, reason: problem),
                  child: FigureText(
                    l.choiceProblem(role: role, reason: problem),
                    tone: FrostTextTone.caution,
                  ),
                ),
        ),
      ],
    );
  }
}
