import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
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
}
