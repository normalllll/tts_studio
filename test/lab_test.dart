import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/script.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'review, exclusion and selected retakes follow the recording, not the line',
    () {
      final dir = Directory.systemTemp.createTempSync('studio-review');
      addTearDown(() => dir.deleteSync(recursive: true));
      final script = Script(dir);
      for (var i = 0; i < 5; i++) {
        final line = Line(['A'], 'engine', 'C', {})..locked = i == 1;
        line.takes.add(Take(p.join(dir.path, '$i.wav'), 'A', 5, {}, {}));
        line.choose(0);
        script.lines.add(line);
      }
      final selected = [for (final l in script.lines) l.take!];
      final report = <Json>[
        for (final (i, take) in selected.indexed)
          {
            'path': take.path,
            'number': i + 1,
            'issues': i == 4 ? [] : ['clip 2.00s'],
            'findings': i == 4
                ? []
                : [
                    {'kind': 'clip', 'start': 2.0, 'end': 2.1},
                  ],
          },
      ];
      final line = script.lines.first;
      line.takes.add(Take(p.join(dir.path, 'new.wav'), 'A', 6, {}, {}));
      line.choose(1);
      expect(applyReport(script, selected, report), false);
      expect(reviewRows(script), isEmpty);
      line.choose(0);
      expect(applyReport(script, selected, report), true);
      script.lines[2].take!.meta['bad'] = false;
      script.lines[3].ignored = true;
      script.lines[4].take!.meta['bad'] = true;
      script.save();
      final reopened = Script.open(script.file);
      final rows = reviewRows(reopened);
      expect(rows.where(suspect).map((r) => r['number']), [1, 2, 5]);
      selectSuspects(reopened, rows);
      expect(reopened.lines.map((l) => l.selected), [
        true,
        false,
        false,
        false,
        true,
      ]);
      final clip = reviewClip(rows.first, findings(rows.first).single);
      expect(clip.start, const Duration(milliseconds: 1150));
      expect(clip.end, const Duration(milliseconds: 3500));
      final first = reopened.lines.first..ignored = true;
      first.choose(1);
      expect(first.ignored, false);
      expect(reviewRows(reopened), hasLength(4));
      first.restore(0);
      expect(first.ignored, true);
      expect(first.take!.path, selected.first.path);
      expect(first.takes, hasLength(2));
    },
  );

  final python = Platform.environment['STUDIO_LAB_PYTHON'];
  test(
    'bundled local worker checks audio and identifies duplicate recordings',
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
        rows.add({'path': path, 'text': text});
      }
      rows.add({...rows.last, 'text': 'different label'});
      final scanned = jsonList(
        await runLab(python!, {'action': 'analyze', 'rows': rows}),
      ).map(jsonObject).toList();
      expect(scanned.last['issues'], contains('duplicate'));
      expect(scanned.first['text'], rows.first['text']);
      expect(scanned.first['seconds'], closeTo(1, .001));
      expect(scanned.first['f0'], greaterThan(0));
    },
    skip: python == null
        ? 'Set STUDIO_LAB_PYTHON for local audio analysis'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
