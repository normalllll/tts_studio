import 'package:flutter/foundation.dart';

import 'package:tts_studio/engines/models.dart';

enum EngineMode {
  managed,
  external;

  static EngineMode parse(Object? value) =>
      value == 'external' ? EngineMode.external : EngineMode.managed;
}

@immutable
class EngineConfig {
  const EngineConfig({
    this.mode = EngineMode.managed,
    this.url = '',
    this.autoStart = false,
    this.startOnDemand = false,
    this.settings = const {},
  });

  final EngineMode mode;
  final String url;
  final bool autoStart;
  final bool startOnDemand;
  final Json settings;

  factory EngineConfig.fromJson(Object? value) {
    final json = jsonObject(value);
    return EngineConfig(
      mode: EngineMode.parse(json['mode']),
      url: json['url'] as String? ?? '',
      autoStart: json['auto_start'] == true,
      startOnDemand: json['start_on_demand'] == true,
      settings: jsonObject(json['settings']),
    );
  }

  Json toJson() => {
    'mode': mode.name,
    'url': url,
    'auto_start': autoStart,
    'start_on_demand': startOnDemand,
    'settings': settings,
  };

  EngineConfig copyWith({
    EngineMode? mode,
    String? url,
    bool? autoStart,
    bool? startOnDemand,
    Json? settings,
  }) => EngineConfig(
    mode: mode ?? this.mode,
    url: url ?? this.url,
    autoStart: autoStart ?? this.autoStart,
    startOnDemand: startOnDemand ?? this.startOnDemand,
    settings: settings ?? this.settings,
  );
}

@immutable
class Preset {
  const Preset({required this.name, required this.params});

  final String name;
  final Json params;

  factory Preset.fromJson(Object? value) {
    final json = jsonObject(value);
    return Preset(
      name: json['name'] as String? ?? '',
      params: jsonObject(json['params']),
    );
  }

  Json toJson() => {'name': name, 'params': params};
}

/// The persisted settings document. Unknown keys are carried through so a
/// newer core's fields survive a save from this UI.
@immutable
class StudioSettings {
  const StudioSettings(this._raw);

  final Json _raw;

  factory StudioSettings.fromJson(Object? value) =>
      StudioSettings(jsonObject(value));

  Json toJson() => _raw;

  Json get _gateway => jsonObject(_raw['gateway']);
  String get gatewayHost => _gateway['host'] as String? ?? '127.0.0.1';
  int get gatewayPort => (_gateway['port'] as num?)?.toInt() ?? 9880;
  bool get gatewayAutoStart => _gateway['auto_start'] != false;

  List<String> get engineDirs =>
      jsonList(_raw['engine_dirs']).whereType<String>().toList();
  String get outputDir => _raw['output_dir'] as String? ?? 'user/outputs';
  String get assetDir => _raw['asset_dir'] as String? ?? 'library';

  /// 0 means no limit.
  int get maxRunningEngines =>
      (_raw['max_running_engines'] as num?)?.toInt() ?? 1;

  /// Id of the source models are downloaded from; empty chooses one.
  String get modelSource => _raw['model_source'] as String? ?? '';
  bool get trimSilence => _raw['trim_silence'] == true;

  EngineConfig engine(String id) =>
      EngineConfig.fromJson(jsonObject(_raw['engines'])[id]);

  List<Preset> presets(String engineId) =>
      jsonList(jsonObject(_raw['presets'])[engineId])
          .map(Preset.fromJson)
          .toList();

  Json get _jianying => jsonObject(_raw['jianying']);
  String? get jianyingEngine => _jianying['engine'] as String?;
  Json get jianyingParams => jsonObject(_jianying['params']);
  bool get jianyingSaveHistory => _jianying['save_history'] != false;

  StudioSettings _with(String key, Object? value) =>
      StudioSettings({..._raw, key: value});

  StudioSettings withGateway({String? host, int? port, bool? autoStart}) =>
      _with('gateway', {
        ..._gateway,
        'host': ?host,
        'port': ?port,
        'auto_start': ?autoStart,
      });

  StudioSettings withEngineDirs(List<String> dirs) =>
      _with('engine_dirs', dirs);
  StudioSettings withOutputDir(String dir) => _with('output_dir', dir);
  StudioSettings withAssetDir(String dir) => _with('asset_dir', dir);
  StudioSettings withMaxRunningEngines(int count) =>
      _with('max_running_engines', count);
  StudioSettings withModelSource(String id) => _with('model_source', id);
  StudioSettings withTrimSilence(bool trim) => _with('trim_silence', trim);

  StudioSettings withEngine(String id, EngineConfig config) =>
      _with('engines', {...jsonObject(_raw['engines']), id: config.toJson()});

  StudioSettings withJianying({
    String? engine,
    Json? params,
    bool? saveHistory,
  }) => _with('jianying', {
    ..._jianying,
    'engine': ?engine,
    'params': ?params,
    'save_history': ?saveHistory,
  });

  StudioSettings withPresets(String engineId, List<Preset> presets) =>
      _with('presets', {
        ...jsonObject(_raw['presets']),
        engineId: [for (final preset in presets) preset.toJson()],
      });
}
