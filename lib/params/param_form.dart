import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/desktop.dart';
import 'package:frost_ui/frost_ui.dart';

import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/library/import_dialog.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/steady.dart';
import 'package:tts_studio/src/rust/api/assets.dart';

/// Renders any engine's declared parameters, grouped, with defaults and
/// comments. Values are the full set (defaults already applied).
class ParamForm extends ConsumerWidget {
  const ParamForm({
    required this.specs,
    required this.groups,
    required this.values,
    required this.onChanged,
    this.foldAdvanced = true,
    this.enabled = true,
    super.key,
  });

  final List<ParamSpec> specs;
  final List<ParamGroup> groups;
  final Json values;
  final void Function(String key, Object? value) onChanged;

  /// Whether advanced parameters follow in a closed disclosure instead of
  /// showing in their groups with the rest.
  final bool foldAdvanced;
  final bool enabled;

  /// Applies a change, then resets any option list whose current choice is
  /// no longer offered (for example a reference clip of another speaker).
  void _change(String key, Object? value) {
    onChanged(key, value);
    final next = {...values, key: value};
    for (final spec in specs.whereType<EnumParam>()) {
      if (spec.key == key) continue;
      if (!spec.offers(next[spec.key], next) &&
          spec.offers(spec.defaultValue, next)) {
        onChanged(spec.key, spec.defaultValue);
        next[spec.key] = spec.defaultValue;
      }
    }
  }

  static const _scales = {'lora_scale', 's2mel_lora_scale'};

  /// The scale saved with the chosen LoRA; the engines take 1 for others.
  double _ownScale(List<AssetEntry> assets) {
    for (final spec in specs.whereType<AssetParam>()) {
      final chosen = assets
          .where((asset) => asset.directory == values[spec.key])
          .firstOrNull;
      if (chosen?.loraScale case final scale?) return scale;
    }
    return 1;
  }

  /// Whether [spec] takes a trained file of which there is none, beside the
  /// form's LoRA or reference field: it would only be a field nobody can fill.
  bool _useless(ParamSpec spec, List<AssetEntry> assets) =>
      spec is AssetParam &&
      !spec.required &&
      !spec.acceptsWav &&
      (values[spec.key] ?? '') == '' &&
      spec != specs.whereType<AssetParam>().first &&
      assetsFor(assets, spec.kinds, spec.family).isEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref.watch(assetLibraryContentProvider);
    final library = content.value;
    // The choices decide where a field goes, so the form waits for them.
    if (library == null &&
        content.isLoading &&
        specs.any((spec) => spec is AssetParam)) {
      return const SizedBox.shrink();
    }
    final visible = specs.where((s) => s.isVisible(values)).toList();
    // The recording brings its own words.
    String? words;
    if (values.containsKey('semantic_reference') && values['reference'] != '') {
      final asset = library?.assets
          .where((a) => a.directory == values['reference'])
          .firstOrNull;
      if (asset?.text?.trim().isNotEmpty == true) words = asset!.text;
    }
    final scale = _ownScale(library?.assets ?? const []);
    if (!foldAdvanced) return _sections(visible, words, scale);
    final advanced = [
      for (final spec in visible)
        if (spec.advanced || library != null && _useless(spec, library.assets))
          spec,
    ];
    final basic = _sections(
      [
        for (final spec in visible)
          if (!advanced.contains(spec)) spec,
      ],
      words,
      scale,
    );
    if (advanced.isEmpty) return basic;
    // The disclosure keeps its own open state while the form is on screen.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        basic,
        const SizedBox(height: FrostGap.section),
        FrostDisclosure(
          key: const ValueKey('advanced-params'),
          title: t.params.advanced(count: advanced.length),
          child: Padding(
            padding: const EdgeInsets.only(top: FrostGap.group),
            child: _sections(advanced, words, scale),
          ),
        ),
      ],
    );
  }

  /// [fields] in their groups, each group under its label; a group whose
  /// first field is titled like the group lets that field head it. [words]
  /// are those of the chosen reference audio, which then are not edited here;
  /// [scale] is the one a LoRA is used with while its parameter is automatic.
  Widget _sections(List<ParamSpec> fields, String? words, double scale) {
    final known = {for (final g in groups) g.key};
    final sections = <(ParamGroup?, List<ParamSpec>)>[
      (
        null,
        fields
            .where((s) => s.group == null || !known.contains(s.group))
            .toList(),
      ),
      for (final group in groups)
        (group, fields.where((s) => s.group == group.key).toList()),
    ].where((section) => section.$2.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (group, fields)) in sections.indexed) ...[
          if (index > 0) const SizedBox(height: FrostGap.section),
          if (group != null &&
              fields.first.title != group.label.or(group.key)) ...[
            _GroupLabel(group: group),
            const SizedBox(height: FrostGap.group),
          ],
          for (final (i, spec) in fields.indexed) ...[
            if (i > 0) const SizedBox(height: FrostGap.group),
            ParamField(
              key: ValueKey(spec.key),
              spec: spec,
              value: spec.key == 'ref_text'
                  ? words ?? values[spec.key]
                  : values[spec.key],
              values: values,
              automatic: _scales.contains(spec.key) ? scale : null,
              error: spec.key == 'ref_text' && words != null
                  ? null
                  : validateValue(spec, values[spec.key], values),
              enabled: enabled && !(spec.key == 'ref_text' && words != null),
              onChanged: (value) => _change(spec.key, value),
            ),
          ],
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.group});
  final ParamGroup group;

  @override
  Widget build(BuildContext context) {
    final label = FrostText(
      group.label.or(group.key),
      role: FrostTextRole.footnote,
      tone: FrostTextTone.secondary,
      weight: FrostTextWeight.medium,
    );
    final comment = group.comment?.text ?? '';
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: comment.isEmpty
          ? label
          : FrostTooltip(message: comment, child: label),
    );
  }
}

/// One parameter: its label row (title, required marker, error, reset, auto
/// and inline controls), the control below it, then the comment. Neither a
/// changed value nor an error moves any of them.
class ParamField extends StatelessWidget {
  const ParamField({
    required this.spec,
    required this.value,
    required this.onChanged,
    this.values = const {},
    this.automatic,
    this.error,
    this.enabled = true,
    super.key,
  });

  final ParamSpec spec;
  final Object? value;

  /// All current values of the form, for option conditions.
  final Json values;

  /// What the engine uses while the parameter is automatic, when that is known.
  final num? automatic;
  final ValueChanged<Object?> onChanged;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isAuto = spec.nullable && value == null;
    final changed =
        value != spec.defaultValue &&
        (spec.defaultValue != null || spec.nullable);

    // A picker or a file is reset by choosing again.
    final reset = switch (spec) {
      PathParam() || AssetParam() => null,
      EnumParam() when !spec.nullable => null,
      _ when spec.defaultValue == null && !spec.nullable => null,
      _ => Visibility.maintain(
        visible: changed,
        child: FrostButton.icon(
          icon: FrostIconSet.of(context).refresh,
          label: t.params.resetOne,
          size: FrostControlSize.small,
          onPressed: enabled && changed
              ? () => onChanged(spec.defaultValue)
              : null,
        ),
      ),
    };
    final auto = spec.nullable && spec is! EnumParam && spec is! AssetParam
        ? FrostTooltip(
            message: isAuto ? t.params.autoOn : t.params.autoOff,
            child: FrostTag(
              label: t.params.auto,
              selected: isAuto,
              onPressed: enabled
                  ? () =>
                        onChanged(isAuto ? automatic ?? _fallback(spec) : null)
                  : null,
            ),
          )
        : null;
    Widget? headerTrailing;
    Widget? body;
    switch (spec) {
      case NumberParam number:
        headerTrailing = _NumberBox(
          spec: number,
          value: value as num? ?? automatic,
          isAuto: isAuto,
          enabled: enabled && !isAuto,
          onChanged: onChanged,
        );
        if (number.slidable) {
          // A slider always points at a value, so there is none to show while
          // the engine's own is unknown.
          body = Visibility.maintain(
            visible: !isAuto || automatic != null,
            child: _NumberSlider(
              spec: number,
              value: value as num? ?? automatic,
              enabled: enabled && !isAuto,
              onChanged: onChanged,
            ),
          );
        }
      case BoolParam():
        headerTrailing = FrostSwitch(
          value: value == true,
          semanticLabel: spec.title,
          onChanged: enabled ? onChanged : null,
        );
      case EnumParam enumeration:
        body = _EnumControl(
          spec: enumeration,
          value: value,
          values: values,
          enabled: enabled,
          onChanged: onChanged,
        );
      case StringParam text:
        body = _StringControl(
          spec: text,
          value: value as String?,
          enabled: enabled,
          onChanged: onChanged,
        );
      case PathParam path:
        body = _PathControl(
          spec: path,
          value: value as String?,
          enabled: enabled,
          onChanged: onChanged,
        );
      case AssetParam asset:
        body = _AssetControl(
          spec: asset,
          value: value as String?,
          enabled: enabled,
          onChanged: onChanged,
        );
    }

    final header = Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, space) => Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: space.maxWidth * .75),
                  // Same style as the label Frost fields draw above themselves.
                  child: FrostText(
                    spec.title,
                    role: FrostTextRole.subheadline,
                    tone: FrostTextTone.secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (spec.required)
                  const FrostText(
                    ' *',
                    role: FrostTextRole.subheadline,
                    tone: FrostTextTone.secondary,
                  ),
                const SizedBox(width: FrostGap.related),
                Expanded(
                  child: switch (error) {
                    final error? => FrostTooltip(
                      message: error,
                      child: FrostText(
                        error,
                        role: FrostTextRole.footnote,
                        tone: FrostTextTone.negative,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    null => const SizedBox.shrink(),
                  },
                ),
              ],
            ),
          ),
        ),
        ?reset,
        if (auto != null) ...[
          auto,
          if (headerTrailing != null) const SizedBox(width: FrostGap.related),
        ],
        ?headerTrailing,
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (body != null) ...[
          const SizedBox(height: FrostGap.related),
          FrostHiddenFieldLabels(child: body),
        ],
        // A chosen recording says its words here instead.
        if (spec.comment case final comment? when spec is! AssetParam)
          Padding(
            padding: const EdgeInsets.only(top: FrostGap.inline),
            child: FrostText(
              comment.text,
              role: FrostTextRole.footnote,
              tone: FrostTextTone.secondary,
            ),
          ),
      ],
    );
  }

  static Object? _fallback(ParamSpec spec) => switch (spec) {
    NumberParam(:final min, :final max, :final integer) =>
      min != null && max != null
          ? (integer ? ((min + max) / 2).round() : _snap((min + max) / 2, 0.01))
          : (integer ? 0 : 1.0),
    BoolParam() => false,
    StringParam() || PathParam() || AssetParam() => '',
    EnumParam(:final options) =>
      options
          .firstWhere((o) => o.value != null, orElse: () => options.first)
          .value,
  };
}

double _snap(num value, num step) =>
    double.parse(((value / step).round() * step).toStringAsFixed(6));

/// Decimal places a number parameter shows: enough for its step.
int numberDecimals(NumberParam spec) {
  if (spec.integer) return 0;
  final step = spec.step ?? 0.01;
  if (step >= 1) return 0;
  return math.min(4, math.max(0, -(math.log(step) / math.ln10).floor()));
}

String formatNumber(num value, NumberParam spec) {
  if (spec.integer) return value.round().toString();
  var text = value.toStringAsFixed(math.min(numberDecimals(spec) + 1, 4));
  if (text.contains('.')) {
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  return text;
}

/// Text field that follows external value changes unless it has focus. With
/// [commitOnBlur], edits are reported on submit and on focus loss only.
class SyncedTextField extends StatefulWidget {
  const SyncedTextField({
    required this.value,
    required this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.minLines = 1,
    this.maxLines = 1,
    this.placeholder,
    this.label,
    this.help,
    this.error,
    this.monospace = false,
    this.commitOnBlur = false,
    super.key,
  });

  final String value;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final int minLines;
  final int maxLines;
  final String? placeholder;
  final String? label;
  final String? help;
  final String? error;
  final bool monospace;
  final bool commitOnBlur;

  @override
  State<SyncedTextField> createState() => _SyncedTextFieldState();
}

class _SyncedTextFieldState extends State<SyncedTextField> {
  late final _controller = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && widget.commitOnBlur) {
        widget.onSubmitted?.call(_controller.text);
      }
    });
  }

  @override
  void didUpdateWidget(SyncedTextField old) {
    super.didUpdateWidget(old);
    if (widget.value != _controller.text &&
        (!_focus.hasFocus ||
            widget.commitOnBlur && widget.value != old.value)) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FrostTextField(
    controller: _controller,
    focusNode: _focus,
    enabled: widget.enabled,
    minLines: widget.minLines,
    maxLines: widget.maxLines,
    placeholder: widget.placeholder,
    label: widget.label,
    help: widget.help,
    error: widget.error,
    monospace: widget.monospace,
    onChanged: widget.commitOnBlur ? null : widget.onChanged,
    onSubmitted: widget.onSubmitted,
  );
}

/// Bounds for a number field whose parameter declares none.
const _unbounded = 1e9;

class _NumberBox extends StatelessWidget {
  const _NumberBox({
    required this.spec,
    required this.value,
    required this.isAuto,
    required this.enabled,
    required this.onChanged,
  });

  final NumberParam spec;
  final num? value;
  final bool isAuto;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  static const _compactWidth = 96.0;
  static const _wideWidth = 140.0;

  @override
  Widget build(BuildContext context) {
    final min = spec.min ?? -_unbounded;
    final max = math.max(spec.max ?? _unbounded, min);
    final current = (value ?? spec.defaultValue as num? ?? spec.min ?? 0).clamp(
      min,
      max,
    );
    return FrostControlScope(
      enabled: enabled,
      child: SizedBox(
        width: spec.slidable ? _compactWidth : _wideWidth,
        // The header beside it shows the title; a field label would repeat
        // it above the box.
        child: Semantics(
          label: spec.title,
          // No figure for a value the engine keeps to itself.
          child: isAuto && value == null
              ? FrostTextField(
                  size: FrostControlSize.compact,
                  enabled: false,
                  placeholder: spec.key == 'seed'
                      ? t.params.random
                      : t.params.auto,
                )
              : FrostNumberField(
                  value: current,
                  min: min,
                  max: max,
                  step: spec.step ?? (spec.integer ? 1 : 0.01),
                  decimals: numberDecimals(spec),
                  size: FrostControlSize.compact,
                  onChanged: enabled
                      ? (next) => onChanged(
                          spec.integer ? next.round() : next.toDouble(),
                        )
                      : null,
                ),
        ),
      ),
    );
  }
}

class _NumberSlider extends StatelessWidget {
  const _NumberSlider({
    required this.spec,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final NumberParam spec;
  final num? value;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final min = spec.min!.toDouble();
    final max = spec.max!.toDouble();
    final step =
        spec.step?.toDouble() ?? (spec.integer ? 1.0 : (max - min) / 100);
    final divisions = ((max - min) / step).round();
    final current = (value ?? spec.defaultValue as num? ?? min)
        .toDouble()
        .clamp(min, max);
    return FrostSlider(
      value: current,
      min: min,
      max: max,
      divisions: divisions > 0 && divisions <= 2000 ? divisions : null,
      semanticLabel: spec.title,
      onChanged: enabled
          ? (v) => onChanged(spec.integer ? v.round() : _snap(v, step))
          : null,
    );
  }
}

/// Plays or pauses a local audio preview through the app's one player.
class AudioPreviewButton extends ConsumerWidget {
  const AudioPreviewButton({required this.path, super.key});
  final String? path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    final playback = ref.watch(playbackProvider);
    final playing = path != null && playback.path == path && playback.playing;
    final icons = FrostIconSet.of(context);
    return FrostButton.icon(
      icon: playing ? icons.pause : icons.play,
      label: playing ? t.common.pause : t.params.preview,
      onPressed: path == null || path.isEmpty
          ? null
          : () => ref.read(playbackProvider.notifier).toggle(path),
    );
  }
}

class _EnumControl extends StatelessWidget {
  const _EnumControl({
    required this.spec,
    required this.value,
    required this.values,
    required this.enabled,
    required this.onChanged,
  });

  final EnumParam spec;
  final Object? value;
  final Json values;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  static const _segmentLimit = 3;
  static const _segmentLabelLimit = 8;

  /// Whether [spec] shows as segments rather than a menu field.
  static bool segmentedFor(EnumParam spec, Json values) {
    final options = spec.visibleOptions(values);
    return options.length <= _segmentLimit &&
        options.every(
          (o) =>
              o.title.characters.length <= _segmentLabelLimit &&
              o.audio == null,
        );
  }

  @override
  Widget build(BuildContext context) {
    final options = spec.visibleOptions(values);
    final segmented = segmentedFor(spec, values);
    final pickerOptions = [
      for (final option in options)
        FrostPickerOption<Object?>(
          value: option.value,
          label: option.title,
          subtitle: segmented ? null : option.comment?.text,
          leading: option.audio == null
              ? null
              : FrostGlyph.icon(FrostIconSet.of(context).volumeOn),
        ),
    ];
    final change = enabled ? onChanged : null;
    if (segmented) {
      return FrostPicker<Object?>.segmented(
        label: spec.title,
        options: pickerOptions,
        value: value,
        onChanged: change,
      );
    }
    final audio = options.where((o) => o.value == value).firstOrNull?.audio;
    return BesideField(
      field: FrostPicker<Object?>.menu(
        label: spec.title,
        options: pickerOptions,
        value: value,
        onChanged: change,
      ),
      beside: [
        if (options.any((option) => option.audio != null))
          AudioPreviewButton(path: audio),
      ],
    );
  }
}

class _StringControl extends StatelessWidget {
  const _StringControl({
    required this.spec,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final StringParam spec;
  final String? value;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  static final _separator = RegExp(r'\s*[,，]\s*');

  List<String> get _parts => (value ?? '')
      .split(_separator)
      .where((p) => p.trim().isNotEmpty)
      .toList();

  void _toggle(String tag) {
    final parts = _parts;
    if (!parts.remove(tag)) parts.add(tag);
    final cjk = parts.any((p) => RegExp(r'[\u4e00-\u9fff]').hasMatch(p));
    onChanged(parts.join(cjk ? '，' : ', '));
  }

  @override
  Widget build(BuildContext context) {
    final parts = _parts.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: spec.title,
          child: SyncedTextField(
            value: value ?? '',
            enabled: enabled,
            minLines: spec.multiline ? 3 : 1,
            maxLines: spec.multiline ? 3 : 1,
            placeholder: spec.placeholder?.text,
            onChanged: onChanged,
          ),
        ),
        if (spec.suggestions.isNotEmpty) ...[
          const SizedBox(height: FrostGap.related),
          FrostWrap(
            children: [
              for (final suggestion in spec.suggestions)
                _Suggestion(
                  suggestion: suggestion,
                  selected: parts.contains(suggestion.value?.toString() ?? ''),
                  onPressed: enabled
                      ? () => _toggle(suggestion.value?.toString() ?? '')
                      : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.suggestion,
    required this.selected,
    required this.onPressed,
  });

  final Choice suggestion;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tag = FrostTag(
      label: suggestion.title,
      selected: selected,
      onPressed: onPressed,
    );
    final comment = suggestion.comment?.text ?? '';
    return comment.isEmpty ? tag : FrostTooltip(message: comment, child: tag);
  }
}

class _PathControl extends StatelessWidget {
  const _PathControl({
    required this.spec,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final PathParam spec;
  final String? value;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  Future<void> _browse() async {
    if (spec.isAudio) return _chooseRecording();
    final String? path;
    if (spec.directory) {
      path = (await FilePicker.pickDirectory(dialogTitle: spec.title))
          ?.toFilePath();
    } else {
      final file = await FilePicker.pickFile(
        dialogTitle: spec.title,
        type: spec.extensions.isEmpty ? FileType.any : FileType.custom,
        allowedExtensions: spec.extensions.isEmpty ? null : spec.extensions,
      );
      path = file?.path;
    }
    if (path != null) onChanged(path);
  }

  /// Engines read WAV files only, so any other recording is converted.
  Future<void> _chooseRecording() async {
    try {
      final path = await pickRecording();
      if (path != null) onChanged(await recordingAsWav(path: path));
    } catch (error) {
      FrostToast.error(errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = value ?? '';
    final field = FrostControlScope(
      enabled: enabled,
      child: FrostPathField(
        path: path.isEmpty ? null : path,
        label: spec.title,
        placeholder: spec.directory
            ? t.params.chooseFolder
            : spec.isAudio
            ? t.params.chooseRecording
            : t.params.chooseFile,
        onChoose: enabled ? _browse : null,
      ),
    );
    return BesideField(
      field: field,
      beside: [if (spec.isAudio) AudioPreviewButton(path: path)],
    );
  }
}

/// A menu of the library assets the parameter accepts. One that takes
/// recordings can also import one here.
class _AssetControl extends ConsumerWidget {
  const _AssetControl({
    required this.spec,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final AssetParam spec;
  final String? value;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final entry = await chooseReference(context, ref);
    if (entry != null) onChanged(entry.directory);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(assetLibraryContentProvider);
    final assets = assetsFor(
      library.value?.assets ?? const [],
      spec.kinds,
      spec.family,
    );
    final path = value ?? '';
    final selected = assets.where((a) => a.directory == path).firstOrNull;
    final isWav = path.toLowerCase().endsWith('.wav');
    final preview = selected?.previewPath ?? (isWav ? path : null);
    final field = FrostPicker<String>.menu(
      label: spec.title,
      value: path,
      options: [
        if (!spec.required || spec.omitWhenHidden)
          FrostPickerOption(value: '', label: t.params.noAsset),
        for (final asset in assets)
          FrostPickerOption(
            value: asset.directory,
            label: asset.name,
            subtitle: assetSummary(asset),
          ),
        // A WAV file, or a folder the library does not list.
        if (path.isNotEmpty && selected == null)
          FrostPickerOption(
            value: path,
            label: pathLabel(path),
            subtitle: isWav ? path : t.params.notInLibrary,
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
    // The words of the chosen recording, else what there is to know about the
    // choice, in the same lines.
    final words = spec.acceptsWav ? selected?.text : null;
    final note = assets.isEmpty && path.isEmpty
        ? spec.acceptsWav
              ? t.params.noReferences
              : spec.comment?.text ?? t.params.noAssets
        : spec.comment?.text;
    Widget text(String text, int? maxLines) => FrostText(
      text,
      content: maxLines != null,
      role: FrostTextRole.footnote,
      tone: FrostTextTone.secondary,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BesideField(
          field: field,
          beside: [
            if (spec.acceptsWav) AudioPreviewButton(path: preview),
            if (spec.acceptsWav)
              FrostButton.icon(
                icon: AppIcons.recording,
                label: t.params.chooseRecording,
                onPressed: enabled ? () => _import(context, ref) : null,
              ),
          ],
        ),
        if (note != null || spec.acceptsWav)
          Padding(
            padding: const EdgeInsets.only(top: FrostGap.inline),
            child: Steady(
              alignment: AlignmentDirectional.topStart,
              reserve: [text(note ?? ' ', null)],
              child: words == null
                  ? text(note ?? ' ', null)
                  : FrostTooltip(message: words, child: text(words, 1)),
            ),
          ),
      ],
    );
  }
}

/// A field with controls beside it.
class BesideField extends StatelessWidget {
  const BesideField({required this.field, required this.beside, super.key});
  final Widget field;
  final List<Widget> beside;

  @override
  Widget build(BuildContext context) {
    if (beside.isEmpty) return field;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: field),
        for (final control in beside) ...[
          const SizedBox(width: FrostGap.inline),
          control,
        ],
      ],
    );
  }
}
