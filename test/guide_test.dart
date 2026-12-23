import 'package:flutter_test/flutter_test.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/guide/logic.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/models.dart';
import 'package:tts_studio/src/rust/api/problem.dart';

AssetEntry _asset(String id, String kind, {String? family}) => AssetEntry(
  id: id,
  directory: 'library/$id',
  kind: kind,
  name: id,
  family: family,
);

void main() {
  test('voices go to the parameters that accept them', () {
    final specs = parseParams([
      {
        'key': 'reference',
        'type': 'asset',
        'kinds': ['reference'],
      },
      {
        'key': 'lora',
        'type': 'asset',
        'kinds': ['s2mel_lora'],
        'family': 'index_tts2',
      },
      {
        'key': 'emotion',
        'type': 'asset',
        'kinds': ['reference'],
      },
      {'key': 'speed', 'type': 'float'},
    ]);
    expect(
      voiceParams(
        specs,
        {'speed': 1.2, 'emotion': 'library/old', 'lora': 'library/other'},
        [
          _asset('voice', 's2mel_lora', family: 'index_tts2'),
          _asset('clip', 'reference'),
        ],
      ),
      {'speed': 1.2, 'lora': 'library/voice', 'reference': 'library/clip'},
    );
  });

  test('a base model counts when an engine is set to it or could be', () {
    ModelEntry entry(ModelPhase phase) => ModelEntry(
      id: 'large',
      name: 'large',
      descriptionJson: '{}',
      engineId: 'irodori',
      baseModel: 'irodori-v4-large',
      languages: const [],
      downloadBytes: BigInt.one,
      installedBytes: BigInt.one,
      diskBytes: BigInt.one,
      converts: true,
      path: 'models/large.gguf',
      phase: phase,
      done: BigInt.zero,
      total: BigInt.one,
      bytesPerSecond: BigInt.zero,
    );
    const engines = [
      EngineModel(
        engineId: 'irodori',
        setting: 'model',
        path: 'models/small.gguf',
        baseModel: 'irodori-v4.1-small',
      ),
      EngineModel(
        engineId: 'qwen3tts',
        setting: 'base_model',
        path: 'gone.gguf',
        problem: Problem(code: ProblemCode.notFound, detail: 'gone.gguf'),
      ),
    ];
    final installed = [entry(ModelPhase.installed)];
    expect(modelFor('irodori-v4.1-small', engines, const [])!.path, isNull);
    expect(
      modelFor('irodori-v4-large', engines, installed)!.path,
      'models/large.gguf',
    );
    expect(
      modelFor('irodori-v4-large', engines, [entry(ModelPhase.paused)]),
      isNull,
    );
    expect(modelFor('qwen3-tts-12hz-1.7b-base', engines, installed), isNull);
  });
}
