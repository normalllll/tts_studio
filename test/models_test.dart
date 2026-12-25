import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/locale_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/settings/models.dart';

void main() {
  setUp(() {
    configurePluralRules();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  test('Qwen LoRA and clone modes send only their active inputs', () {
    final specs = EngineDescription.fromJson(
      jsonDecode(File('engines/qwen3tts/params.json').readAsStringSync()),
    ).params;
    final clone = requestParams(specs, {'reference': 'clip.wav'});
    expect(clone['reference'], 'clip.wav');
    expect(clone.containsKey('lora_scale'), isFalse);
    expect(clone.containsKey('semantic_reference'), isFalse);
    final edited = {
      'lora': 'trained',
      'reference': 'clip.wav',
      'ref_text': 'old',
    };
    final pure = requestParams(specs, edited);
    expect(pure['semantic_reference'], isFalse);
    expect(pure.containsKey('reference'), isFalse);
    expect(pure.containsKey('ref_text'), isFalse);
    final joint = requestParams(specs, {...edited, 'semantic_reference': true});
    expect(joint['reference'], 'clip.wav');
    final text = specs.firstWhere((s) => s.key == 'ref_text');
    expect(validateValue(text, '', joint), isNotNull);
    expect(validateValue(text, '', clone), isNull);
  });

  final description = EngineDescription.fromJson({
    'protocol': 1,
    'max_text_chars': 100,
    'groups': [
      {
        'key': 'speaker',
        'label': {'zh': '参考音频', 'en': 'Reference audio'},
      },
    ],
    'params': [
      {
        'key': 'mode',
        'type': 'enum',
        'default': 'clone',
        'group': 'speaker',
        'options': [
          {'value': 'clone', 'label': 'Clone'},
          {'value': 'design'},
        ],
      },
      {
        'key': 'ref_audio',
        'type': 'file',
        'kind': 'audio',
        'default': '',
        'required': true,
        'visible_when': {'mode': 'clone'},
      },
      {'key': 'steps', 'type': 'int', 'default': 32, 'min': 4, 'max': 64},
      {'key': 'speed', 'type': 'float', 'default': null, 'nullable': true},
      {'key': 'future', 'type': 'unknown-type', 'default': 1},
    ],
  });

  test('engine texts follow the interface language, then English', () {
    final both = LocalizedText.parse({'zh': '参考音频', 'en': 'Reference audio'})!;
    expect(both.text, 'Reference audio');
    LocaleSettings.setLocaleSync(AppLocale.zhCn);
    expect(both.text, '参考音频');
    expect(LocalizedText.parse({'en': 'Seed', '': 'seed'})!.text, 'Seed');
    expect(LocalizedText.parse('plain')!.text, 'plain');
    expect(LocalizedText.parse({'ja': 'こえ'})!.text, 'こえ');
  });

  test('parses asset parameters and requires a choice when asked to', () {
    final params = parseParams([
      {
        'key': 'lora',
        'type': 'asset',
        'kinds': ['qwen3_lora'],
        'family': 'qwen3_tts',
        'default': '',
      },
      {
        'key': 'reference',
        'type': 'asset',
        'kinds': ['reference'],
        'default': '',
        'required': true,
      },
    ]);
    final [lora as AssetParam, reference as AssetParam] = params;
    expect(lora.family, 'qwen3_tts');
    expect(lora.acceptsWav, isFalse);
    expect(reference.acceptsWav, isTrue);
    expect(validateValue(lora, '', const {}), isNull);
    expect(validateValue(reference, '', const {}), t.params.required);
    expect(validateValue(reference, 'C:/clip.wav', const {}), isNull);
  });

  test('parses typed parameters and skips unknown types', () {
    expect(description.params.map((p) => p.key), [
      'mode',
      'ref_audio',
      'steps',
      'speed',
    ]);
    expect(description.params[0], isA<EnumParam>());
    expect((description.params[1] as PathParam).isAudio, isTrue);
    expect((description.params[2] as NumberParam).hasRange, isTrue);
    expect(description.groups.single.label!.text, 'Reference audio');
  });

  test('fills defaults without overriding edits', () {
    final values = withDefaults(description.params, {'steps': 16});
    expect(values, {
      'mode': 'clone',
      'ref_audio': '',
      'steps': 16,
      'speed': null,
    });
  });

  test('validates only visible fields', () {
    final ref = description.params[1];
    expect(validateValue(ref, '', {'mode': 'clone'}), isNotNull);
    expect(validateValue(ref, '', {'mode': 'design'}), isNull);
    final steps = description.params[2];
    expect(validateValue(steps, 65, const {}), isNotNull);
    expect(validateValue(steps, 32, const {}), isNull);
    expect(validateValue(description.params[3], null, const {}), isNull);
  });

  test('settings edits keep unknown keys', () {
    final settings = StudioSettings.fromJson({
      'gateway': {'host': '127.0.0.1', 'port': 9880, 'auto_start': true},
      'future_field': 1,
    });
    final next = settings
        .withGateway(port: 9999)
        .withEngine('indextts', const EngineConfig(settings: {'model': 'x'}))
        .withJianying(engine: 'indextts');
    final json = next.toJson();
    expect(json['future_field'], 1);
    expect(next.gatewayPort, 9999);
    expect(next.gatewayHost, '127.0.0.1');
    expect(next.engine('indextts').settings['model'], 'x');
    expect(next.jianyingEngine, 'indextts');
    expect(next.jianyingSaveHistory, isTrue);
  });

  test('options follow their own conditions', () {
    final spec =
        ParamSpec.fromJson({
              'key': 'reference',
              'type': 'enum',
              'default': 'auto',
              'options': [
                {'value': 'auto'},
                {
                  'value': 'clip:a',
                  'audio': 'a.wav',
                  'visible_when': {
                    'lora': ['run/checkpoint-1', 'run/checkpoint-2'],
                  },
                },
              ],
            })!
            as EnumParam;
    final onRun = {'lora': 'run/checkpoint-2'};
    final onBase = {'lora': ''};
    expect(spec.options[1].audio, 'a.wav');
    expect(spec.offers('clip:a', onRun), isTrue);
    expect(spec.offers('clip:a', onBase), isFalse);
    expect(validateValue(spec, 'clip:a', onBase), isNotNull);
    expect(validateValue(spec, 'auto', onBase), isNull);
  });
}
