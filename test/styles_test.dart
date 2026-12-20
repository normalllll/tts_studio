import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';

void main() {
  const engine = 'qwen3tts';
  final desc = EngineDescription.fromJson(
    jsonDecode(File('engines/qwen3tts/params.json').readAsStringSync()),
  );
  const voice = AssetEntry(
    id: 'v',
    name: 'C',
    directory: 'voices/C',
    kind: 'qwen3_voice',
  );
  const asset = AssetEntry(
    id: 'r',
    name: 'question',
    directory: 'refs/q',
    kind: 'reference',
    text: '是在问我吗？',
  );
  const assets = [voice, asset];
  const raw = {
    'voice': 'voices/C',
    'seed': 42,
    'semantic_reference': true,
    'reference': 'refs/q',
    'ref_text': 'wrong',
    '_role': 'C',
    '_style': 'question',
    '_mix': {'speed': 1.1, 'pause': .24},
  };
  test('a library transcript takes precedence; relinking replaces stale words and preview', () {
    final broken = resolveStyle(
      engine,
      {...raw, 'reference': 'gone', '_preview': 'gone.wav'},
      desc,
      assets,
    );
    expect(broken.issues, hasLength(2));
    final changed = changeStyle(engine, broken.values, 'reference', 'refs/q');
    expect(changed, isNot(contains('ref_text')));
    final repaired = resolveStyle(engine, changed, desc, assets);
    expect(repaired.issues, isEmpty);
    expect(repaired.values['ref_text'], asset.text);
    expect(repaired.values['seed'], 42);
    expect(repaired.values['_preview'], isNull);
    expect(
      resolveStyle(engine, raw, desc, assets).values['ref_text'],
      asset.text,
    );
    expect(
      resolveStyle(
        engine,
        {'voice': voice.directory, 'semantic_reference': true},
        desc,
        assets,
      ).issues,
      isNotEmpty,
    );
    expect(resolveStyle(engine, {}, desc, assets).issues, isNotEmpty);
    expect(
      resolveStyle(engine, {'reference': asset.directory}, desc, assets).issues,
      isEmpty,
    );
  });
  test(
    'switching characters and legacy voice-only presets discard hidden context',
    () {
      final old = {
        ...raw,
        'semantic_reference': false,
        'seed': -1,
        'continuation': 'codes',
        '_project_context': {},
        'obsolete': 42,
      };
      final values = resolveStyle(engine, old, desc, assets).values;
      expect(values['seed'], isNull);
      for (final key in [
        'reference',
        'ref_text',
        'continuation',
        '_project_context',
        'obsolete',
      ]) {
        expect(values, isNot(contains(key)));
      }
      final next = changeStyle(
        engine,
        {...raw, 'lora_scale': .6, '_preview': 'clip'},
        'voice',
        'other',
      );
      expect(next, {'voice': 'other', 'seed': 42});
      expect(raw['ref_text'], 'wrong');
    },
  );
  test('two styles round-trip through settings, draft and a labelled project without leaking UI fields', () {
    final settings = const StudioSettings({}).withPresets(engine, [
      const Preset(name: 'question', params: raw),
      const Preset(
        name: 'neutral',
        params: {'voice': 'voices/C', '_role': 'C', 'seed': null},
      ),
    ]);
    final list = StudioSettings.fromJson(jsonDecode(jsonEncode(settings)))
        .presets(engine);
    final draft = SynthesisDraft.fromJson(
      jsonDecode(
        jsonEncode(
          SynthesisDraft(engineId: engine, params: {engine: list.first.params}),
        ),
      ),
    );
    final line = Line(['hi'], engine, 'Actor', {})..namedRole = true;
    line.assign(engine, list.first.name, draft.paramsFor(engine));
    expect(line.role, 'Actor');
    expect(line.style, 'question');
    expect(line.effects['pause'], .24);
    expect(line.params.keys.any((k) => k.startsWith('_')), false);
    final copy = Line.read(
      Directory.current,
      jsonObject(jsonDecode(jsonEncode(line))),
    );
    expect(copy.style, 'question');
    copy.assign(engine, list.last.name, list.last.params);
    expect(copy.params['reference'], isNull);
    expect(copy.params['seed'], isNull);
    expect(copy.effects, isEmpty);
  });
}
