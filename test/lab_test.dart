import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/lab.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final python = Platform.environment['STUDIO_LAB_PYTHON'];
  test(
    'bundled local worker screens duplicates and isolates validation text',
    () async {
      final dir = await Directory.systemTemp.createTemp('studio-lab');
      addTearDown(() => dir.delete(recursive: true));
      final rows = <Json>[];
      for (final (i, text) in [
        'This is the first statement.',
        'This is the first statement!',
        '第二句',
        '完全不同的台词',
      ].indexed) {
        final path = p.join(dir.path, '$i.wav');
        final data = Int16List.fromList(
          List.generate(
            rate,
            (j) => (sin(2 * pi * j / (200 + i * 5)) * 5000).round(),
          ),
        );
        await wave(path, data.buffer.asUint8List());
        rows.add({'path': path, 'text': text, 'selected': true});
      }
      rows.add({...rows.last, 'text': 'different label'});
      final scanned = jsonList(
        await runLab(python!, {'action': 'analyze', 'rows': rows}),
      ).map(jsonObject).toList();
      expect(scanned.last['issues'], contains('duplicate'));
      final out = p.join(dir.path, 'dataset');
      final result = jsonObject(
        await runLab(python, {
          'action': 'dataset',
          'rows': scanned,
          'out': out,
          'texts': ['固定台词'],
        }),
      );
      expect(result['train'], 2);
      expect(result['val'], 1);
      final train = await File(p.join(out, 'train.jsonl')).readAsLines();
      final validation = jsonObject(
        jsonDecode(await File(p.join(out, 'val.jsonl')).readAsString()),
      );
      expect(
        train.map((s) => jsonObject(jsonDecode(s))['audio']),
        isNot(contains(validation['audio'])),
      );
      expect(
        await File(p.join(out, 'evaluation.json')).readAsString(),
        contains('固定台词'),
      );
    },
    skip: python == null
        ? 'Set STUDIO_LAB_PYTHON for local audio analysis'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
