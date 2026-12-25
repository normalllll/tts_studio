import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/actions.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/widgets.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';

/// Opens the choice of engine settings: the synthesis page's, presets, and LoRA models
/// and reference audio straight from the library.
class ChoiceMenu extends ConsumerStatefulWidget {
  const ChoiceMenu({
    required this.title,
    required this.onChosen,
    required this.builder,
    this.current,
    this.saveLabel,
    this.onSave,
    super.key,
  });

  final String title;
  final FutureOr<void> Function(SpeechChoice choice) onChosen;
  final Widget Function(
    BuildContext context,
    FocusNode focus,
    VoidCallback toggle,
  )
  builder;

  /// The choice to keep settings of where the engine stays the same.
  final SpeechChoice? current;
  final String? saveLabel;
  final VoidCallback? onSave;

  @override
  ConsumerState<ChoiceMenu> createState() => _ChoiceMenuState();
}

class _ChoiceMenuState extends ConsumerState<ChoiceMenu> {
  /// Below this the choices are better read above the control.
  static const _least = 160.0;

  /// What a popover keeps free around its content and to the window's edge.
  static const _inset = 16.0, _margin = 8.0;

  /// The height the choices can take below the control.
  var _room = double.infinity;

  /// A popover opens upwards when all of its content does not fit below, so
  /// the content is kept to what fits and scrolls.
  void _measure() {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final bottom = box
        .localToGlobal(Offset(0, box.size.height), ancestor: overlay)
        .dy;
    final title = TextPainter(
      text: TextSpan(
        text: widget.title,
        style: FrostTypography.of(context).style(FrostTextRole.headline),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: 400 - 2 * _inset);
    final room =
        overlay.size.height -
        bottom -
        _margin -
        2 * _inset -
        title.height -
        FrostGap.related;
    title.dispose();
    _room = room < _least * textScale(context) ? double.infinity : room;
  }

  @override
  Widget build(BuildContext context) => FrostPopover(
    title: widget.title,
    builder: (context, focus, toggle) => widget.builder(context, focus, () {
      _measure();
      toggle();
    }),
    contentBuilder: (_, close) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: _room),
      child: SingleChildScrollView(primary: false, child: _choices(close)),
    ),
  );

  Widget _choices(VoidCallback close) {
    final onSave = widget.onSave;
    final onChosen = widget.onChosen;
    return _Choices(
      current: widget.current,
      saveLabel: widget.saveLabel,
      onSave: onSave == null
          ? null
          : () {
              close();
              onSave();
            },
      onPreset: (engine, preset) {
        close();
        // A preset that no longer fits opens its repair dialog.
        attempt(() async {
          final style = await openStyle(ref, engine, preset);
          if (style == null) return;
          await onChosen(
            SpeechChoice(
              engine: engine,
              label: style.name,
              params: style.params,
              preview: style.params['_preview'] as String?,
            ),
          );
        });
      },
      onChoice: (choice) {
        close();
        attempt(() => onChosen(choice));
      },
    );
  }
}

class _Choices extends ConsumerStatefulWidget {
  const _Choices({
    required this.current,
    required this.saveLabel,
    required this.onSave,
    required this.onPreset,
    required this.onChoice,
  });

  final SpeechChoice? current;
  final String? saveLabel;
  final VoidCallback? onSave;
  final void Function(String engine, Preset preset) onPreset;
  final ValueChanged<SpeechChoice> onChoice;

  @override
  ConsumerState<_Choices> createState() => _ChoicesState();
}

class _ChoicesState extends ConsumerState<_Choices> {
  static const _searchFrom = 9;
  final _search = TextEditingController();
  String? _engine;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final library = ref.watch(choiceLibraryProvider);
    final settings = ref.watch(settingsProvider);
    final engines = ref.watch(installedEnginesProvider).value ?? const [];
    final draft = ref.watch(draftProvider);
    final presets = [
      for (final engine in engines)
        for (final preset in settings.presets(engine.id)) (engine, preset),
    ];
    final many =
        presets.length + library.trained.length + library.recordings.length >=
        _searchFrom;
    final query = _search.text.trim().toLowerCase();
    bool matches(String text) => text.toLowerCase().contains(query);
    final shownPresets = [
      for (final (engine, preset) in presets)
        if (matches('${styleLabel(preset)} ${engine.name}')) (engine, preset),
    ];
    final trained = library.trained.where((v) => matches(v.asset.name));
    final loras = trained.where((v) => loraKinds.contains(v.asset.kind));
    final conditions = trained.where((v) => !loraKinds.contains(v.asset.kind));
    final recordings = library.recordings
        .where((v) => matches(v.asset.name))
        .toList();
    // Several engines can imitate a recording; one choice serves them all.
    final speakers = {for (final v in recordings) ...v.engines}.toList();
    final speaker = speakers.contains(_engine)
        ? _engine
        : speakers.contains(widget.current?.engine)
        ? widget.current!.engine
        : speakers.firstOrNull;
    final synthesis = draft.engineId;
    final synthesisName = synthesis == null
        ? null
        : library.shown(
            synthesis,
            library.label(
              synthesis,
              draft.paramsFor(synthesis),
              style: draft.paramsFor(synthesis)['_style'] as String?,
            ),
          );

    Widget asset(LibraryChoice choice, String? engine) => _ChoiceRow(
      label: choice.asset.name,
      detail: choice.blocked ?? library.engineName(engine!),
      preview: choice.asset.previewPath,
      onPressed: choice.blocked != null
          ? null
          : () => widget.onChoice(
              library.choose(choice, engine!, widget.current),
            ),
    );
    String? engineFor(LibraryChoice choice) =>
        choice.engines.contains(widget.current?.engine)
        ? widget.current!.engine
        : choice.engines.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (many) ...[
          FrostTextField(
            controller: _search,
            placeholder: l.searchChoices,
            leading: FrostIconSet.of(context).search,
            clearable: true,
            size: FrostControlSize.compact,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: FrostGap.inline),
        ],
        if (query.isEmpty)
          _ChoiceRow(
            icon: AppIcons.generate,
            label: l.synthesisChoice,
            detail: synthesisName ?? t.synthesis.noEngines,
            onPressed: synthesis == null
                ? null
                : () => attempt(() {
                    final choice = ref.read(synthesisChoiceProvider)();
                    if (choice != null) widget.onChoice(choice);
                  }),
          ),
        if (shownPresets.isNotEmpty) ...[
          _Group(l.presetChoices, first: query.isNotEmpty),
          for (final (engine, preset) in shownPresets)
            _ChoiceRow(
              label: styleLabel(preset),
              detail: engine.name,
              preview: preset.params['_preview'] as String?,
              onPressed: () => widget.onPreset(engine.id, preset),
            ),
        ],
        for (final (title, group) in [
          (l.loraModels, loras),
          (l.conditions, conditions),
        ])
          if (group.isNotEmpty) ...[
            _Group(title, first: false),
            for (final choice in group) asset(choice, engineFor(choice)),
          ],
        if (recordings.isNotEmpty) ...[
          _Group(l.recordings, first: false),
          if (speakers.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: FrostGap.inline),
              child: FrostPicker<String>.menu(
                label: l.recordingsWith,
                size: FrostControlSize.compact,
                value: speaker,
                options: [
                  for (final id in speakers)
                    FrostPickerOption(value: id, label: library.engineName(id)),
                ],
                onChanged: (id) => setState(() => _engine = id),
              ),
            ),
          for (final choice in recordings)
            asset(
              choice,
              choice.engines.contains(speaker) ? speaker : engineFor(choice),
            ),
        ],
        if (query.isNotEmpty &&
            shownPresets.isEmpty &&
            trained.isEmpty &&
            recordings.isEmpty)
          Padding(
            padding: const EdgeInsets.all(FrostGap.related),
            child: Note(l.noMatches),
          ),
        if (widget.saveLabel != null && widget.onSave != null) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: FrostGap.inline),
            child: FrostDivider(),
          ),
          _ChoiceRow(
            icon: AppIcons.presets,
            label: widget.saveLabel!,
            onPressed: widget.onSave,
          ),
        ],
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, {required this.first});

  final String title;
  final bool first;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!first)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: FrostGap.inline),
          child: FrostDivider(),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FrostGap.inline,
          vertical: FrostGap.inline,
        ),
        child: Note(title),
      ),
    ],
  );
}

/// A choice: its clip plays from the triangle, the rest of the row chooses it.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.onPressed,
    this.icon,
    this.detail,
    this.preview,
  });

  final String label;
  final FrostIconData? icon;
  final String? detail;
  final String? preview;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final clip = preview;
    final enabled = onPressed != null;
    return Row(
      children: [
        SizedBox(
          width: 36,
          child: icon != null
              ? Center(
                  child: FrostIcon(
                    icon!,
                    size: 16,
                    color: FrostThemeTokens.of(context).textSecondary,
                  ),
                )
              : clip != null && File(clip).existsSync()
              ? ClipButton(clip)
              : null,
        ),
        Expanded(
          child: FrostClickSurface(
            onPressed: onPressed,
            shape: FrostClickShape.rounded(
              FrostRadius.borderRadius(FrostRadius.sm),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FrostGap.related,
                  vertical: FrostGap.inline,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FrostText(
                        label,
                        tone: enabled ? null : FrostTextTone.disabled,
                        content: true,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (detail != null) ...[
                      const SizedBox(width: FrostGap.group),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: Note(detail!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
