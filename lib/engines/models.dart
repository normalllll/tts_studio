import 'package:flutter/foundation.dart';
import 'package:tts_studio/intl/translations.g.dart';

typedef Json = Map<String, Object?>;

Json jsonObject(Object? value) => value is Map
    ? value.map((k, v) => MapEntry(k.toString(), v))
    : <String, Object?>{};

List<Object?> jsonList(Object? value) => value is List ? value : const [];

/// Text that is either plain or keyed by language tag.
@immutable
class LocalizedText {
  const LocalizedText(this.values);

  final Map<String, String> values;

  static LocalizedText? parse(Object? value) => switch (value) {
    String text => LocalizedText({'': text}),
    Map map => LocalizedText(
      map.map((k, v) => MapEntry(k.toString(), v.toString())),
    ),
    _ => null,
  };

  /// The current interface language, else English, else the plain text.
  String get text =>
      values[LocaleSettings.currentLocale.languageCode] ??
      values['en'] ??
      values[''] ??
      values.values.firstOrNull ??
      '';
}

extension LocalizedTextOrKey on LocalizedText? {
  String or(String fallback) {
    final text = this?.text;
    return text == null || text.isEmpty ? fallback : text;
  }
}

@immutable
class Choice {
  const Choice({
    required this.value,
    this.label,
    this.comment,
    this.audio,
    this.visibleWhen,
  });

  final Object? value;
  final LocalizedText? label;
  final LocalizedText? comment;

  /// Local audio file that previews this option.
  final String? audio;
  final Json? visibleWhen;

  factory Choice.fromJson(Object? json) {
    final map = jsonObject(json);
    return Choice(
      value: map['value'],
      label: LocalizedText.parse(map['label']),
      comment: LocalizedText.parse(map['comment']),
      audio: map['audio'] as String?,
      visibleWhen: map['visible_when'] is Map
          ? jsonObject(map['visible_when'])
          : null,
    );
  }

  bool isVisible(Json values) => conditionsHold(visibleWhen, values);

  String get title => label.or(value?.toString() ?? '—');
}

@immutable
class ParamGroup {
  const ParamGroup({required this.key, this.label, this.comment});

  final String key;
  final LocalizedText? label;
  final LocalizedText? comment;

  factory ParamGroup.fromJson(Object? json) {
    final map = jsonObject(json);
    return ParamGroup(
      key: map['key'] as String? ?? '',
      label: LocalizedText.parse(map['label']),
      comment: LocalizedText.parse(map['comment']),
    );
  }
}

/// One declared parameter. The subtype decides which control renders it.
sealed class ParamSpec {
  ParamSpec(Json json)
    : key = json['key'] as String? ?? '',
      defaultValue = json['default'],
      label = LocalizedText.parse(json['label']),
      comment = LocalizedText.parse(json['comment']),
      group = json['group'] as String?,
      advanced = json['advanced'] == true,
      nullable = json['nullable'] == true,
      omitWhenHidden = json['omit_when_hidden'] == true,
      required = json['required'] == true,
      visibleWhen = json['visible_when'] is Map
          ? jsonObject(json['visible_when'])
          : null;

  final String key;
  final Object? defaultValue;
  final LocalizedText? label;
  final LocalizedText? comment;
  final String? group;
  final bool advanced;
  final bool nullable;
  final bool omitWhenHidden;
  final bool required;
  final Json? visibleWhen;

  String get title => label.or(key);

  static ParamSpec? fromJson(Object? value) {
    final json = jsonObject(value);
    return switch (json['type']) {
      'int' => NumberParam(json, integer: true),
      'float' => NumberParam(json, integer: false),
      'bool' => BoolParam(json),
      'string' => StringParam(json),
      'enum' => EnumParam(json),
      'file' => PathParam(json, directory: false),
      'directory' => PathParam(json, directory: true),
      'asset' => AssetParam(json),
      _ => null,
    };
  }

  bool isVisible(Json values) => conditionsHold(visibleWhen, values);
}

/// `visible_when` semantics shared by parameters and options: every key must
/// hold the given value, or one of the values when a list is given.
bool conditionsHold(Json? conditions, Json values) {
  if (conditions == null) return true;
  for (final MapEntry(:key, value: expected) in conditions.entries) {
    if (key == r'$or') {
      if (expected is! List ||
          !expected.any(
            (group) =>
                group is Map && conditionsHold(jsonObject(group), values),
          )) {
        return false;
      }
      continue;
    }
    final actual = values[key];
    if (expected is Map && expected.containsKey('not')) {
      if (actual == null || actual == expected['not']) return false;
      continue;
    }
    final matches = expected is List
        ? expected.contains(actual)
        : expected == actual;
    if (!matches) return false;
  }
  return true;
}

class NumberParam extends ParamSpec {
  NumberParam(super.json, {required this.integer})
    : min = json['min'] as num?,
      max = json['max'] as num?,
      step = json['step'] as num?;

  final bool integer;
  final num? min;
  final num? max;
  final num? step;

  bool get hasRange => min != null && max != null && max! > min!;

  /// A slider only helps when the range has a draggable number of steps.
  bool get slidable =>
      hasRange &&
      (max! - min!) / (step ?? (integer ? 1 : (max! - min!) / 100)) <= 2000;
}

class BoolParam extends ParamSpec {
  BoolParam(super.json);
}

class StringParam extends ParamSpec {
  StringParam(super.json)
    : multiline = json['multiline'] == true,
      maxLength = json['max_length'] as int?,
      placeholder = LocalizedText.parse(json['placeholder']),
      suggestions = jsonList(json['suggestions']).map(Choice.fromJson).toList();

  final bool multiline;
  final int? maxLength;
  final LocalizedText? placeholder;
  final List<Choice> suggestions;
}

class EnumParam extends ParamSpec {
  EnumParam(super.json)
    : options = jsonList(json['options']).map(Choice.fromJson).toList();

  final List<Choice> options;

  List<Choice> visibleOptions(Json values) =>
      options.where((option) => option.isVisible(values)).toList();

  /// Whether [value] is an option offered under [values].
  bool offers(Object? value, Json values) =>
      visibleOptions(values).any((option) => option.value == value);
}

class PathParam extends ParamSpec {
  PathParam(super.json, {required this.directory})
    : extensions = jsonList(json['extensions']).whereType<String>().toList(),
      kind = json['kind'] as String?;

  final bool directory;
  final List<String> extensions;
  final String? kind;

  bool get isAudio => kind == 'audio';
}

/// A library asset (or, for reference audio, a WAV file), held as its path.
class AssetParam extends ParamSpec {
  AssetParam(super.json)
    : kinds = jsonList(json['kinds']).whereType<String>().toList(),
      family = json['family'] as String?;

  final List<String> kinds;
  final String? family;

  bool get acceptsWav => kinds.contains('reference');
}

List<ParamSpec> parseParams(Object? value) =>
    jsonList(value).map(ParamSpec.fromJson).nonNulls.toList();

/// Values with every declared key present; missing keys take their default.
Json withDefaults(List<ParamSpec> specs, Json values) => {
  for (final spec in specs)
    spec.key: values.containsKey(spec.key)
        ? values[spec.key]
        : spec.defaultValue,
};

/// Studio metadata travels with presets and drafts, never engine requests.
Json engineValues(Json values) =>
    {...values}..removeWhere((k, _) => k.startsWith('_'));

Json cleanStyle(String engine, Json values) {
  final next = {...values}..remove('_project_context');
  if (engine == 'qwen3tts') {
    if ((next['voice'] ?? '') == '') {
      next.remove('semantic_reference');
      next.remove('lora_scale');
    } else if (next['semantic_reference'] != true) {
      next.remove('reference');
      next.remove('ref_text');
      next.remove('continuation');
    }
    if (next['seed'] == -1) next['seed'] = null;
  }
  return next;
}

Json changeStyle(String engine, Json previous, String key, Object? value) {
  final next = {...previous, key: value};
  if (previous[key] == value) return next;
  final voice = const ['voice', 'lora', 'speaker_embedding'].contains(key);
  if (voice || key == 'reference' || key == 'semantic_reference') {
    next.remove('_preview');
    next.remove('_style');
    if (voice || (key == 'reference' && (next['voice'] ?? '') == '')) {
      next.remove('_role');
      next.remove('_mix');
    }
    if (engine == 'qwen3tts') {
      if (voice) {
        next.remove('semantic_reference');
        next.remove('lora_scale');
      }
      if (voice || key == 'semantic_reference') next.remove('reference');
      next.remove('continuation');
      next.remove('ref_text');
    }
  }
  return cleanStyle(engine, next);
}

Json requestParams(List<ParamSpec> specs, Json edited) {
  final values = withDefaults(specs, edited);
  for (final spec in specs) {
    if (spec.omitWhenHidden && !spec.isVisible(values)) values.remove(spec.key);
  }
  return values;
}

/// How an engine takes the voice it speaks with, as its parameters declare it.
extension VoiceSources on List<ParamSpec> {
  AssetParam? get _reference =>
      whereType<AssetParam>().where((spec) => spec.acceptsWav).firstOrNull;

  /// Whether reference audio alone is enough, without a LoRA model.
  bool get zeroShot {
    final reference = _reference;
    if (reference == null) return false;
    final values = withDefaults(this, {reference.key: reference.key});
    return whereType<AssetParam>().every(
      (spec) =>
          !spec.required ||
          !spec.isVisible(values) ||
          (values[spec.key] as String? ?? '').isNotEmpty,
    );
  }

  /// Whether reference audio is needed beside a LoRA model too.
  bool get alwaysNeedsReference =>
      (_reference?.required ?? false) && _reference?.visibleWhen == null;
}

/// Client-side check mirroring the host's validation, for inline feedback.
String? validateValue(ParamSpec spec, Object? value, Json values) {
  if (!spec.isVisible(values)) return null;
  if (spec.key == 'ref_text' &&
      values['semantic_reference'] == true &&
      values['reference'].toString().toLowerCase().endsWith('.wav') &&
      (value == null || value.toString().trim().isEmpty)) {
    return t.params.required;
  }
  final empty = value == null || (value is String && value.trim().isEmpty);
  if (empty) {
    return spec.required && !spec.nullable ? t.params.required : null;
  }
  return switch (spec) {
    NumberParam(:final min, :final max) when value is num =>
      min != null && value < min
          ? t.params.tooSmall(min: min)
          : max != null && value > max
          ? t.params.tooLarge(max: max)
          : null,
    NumberParam() => t.params.notNumber,
    EnumParam() when !spec.offers(value, values) => t.params.chooseAgain,
    _ => null,
  };
}

@immutable
class EngineManifest {
  const EngineManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.homepage,
    required this.directory,
    required this.managed,
    required this.settingGroups,
    required this.settings,
  });

  final String id;
  final String name;
  final String version;
  final LocalizedText? description;
  final String? homepage;
  final String directory;

  /// Whether Studio can launch the engine itself.
  final bool managed;
  final List<ParamGroup> settingGroups;
  final List<ParamSpec> settings;

  factory EngineManifest.fromJson(Object? value) {
    final entry = jsonObject(value);
    final manifest = jsonObject(entry['manifest']);
    return EngineManifest(
      id: manifest['id'] as String? ?? '',
      name: manifest['name'] as String? ?? '',
      version: manifest['version'] as String? ?? '',
      description: LocalizedText.parse(manifest['description']),
      homepage: manifest['homepage'] as String?,
      directory: entry['directory'] as String? ?? '',
      managed: manifest['launch'] != null,
      settingGroups: jsonList(manifest['setting_groups'])
          .map(ParamGroup.fromJson)
          .toList(),
      settings: parseParams(manifest['settings']),
    );
  }
}

/// `GET /describe` of a ready engine.
@immutable
class EngineDescription {
  const EngineDescription({
    required this.name,
    this.model,
    this.weightPrecision,
    required this.maxTextChars,
    required this.groups,
    required this.params,
  });

  final String? name;
  final String? model;

  /// The precision the weights are loaded in.
  final String? weightPrecision;
  final int? maxTextChars;
  final List<ParamGroup> groups;
  final List<ParamSpec> params;

  factory EngineDescription.fromJson(Object? value) {
    final json = jsonObject(value);
    return EngineDescription(
      name: json['name'] as String?,
      model: json['model'] as String?,
      weightPrecision: json['weight_precision'] as String?,
      maxTextChars: json['max_text_chars'] as int?,
      groups: jsonList(json['groups']).map(ParamGroup.fromJson).toList(),
      params: parseParams(json['params']),
    );
  }
}
