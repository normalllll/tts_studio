import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/script.dart';

void main() {
  test('mixed language groups retain source characters and quoted stops', () {
    const source = 'Dr. Chen measured 3.14 kg. Next?\n「本当？」真的！\n再试试。';
    final groups = segment(source);
    expect(groups.expand((g) => g).join(), source);
    expect(groups.first.first, 'Dr. Chen measured 3.14 kg.');
    expect(groups[1].first, '「本当？」');
    expect(groups.length, 3);
    expect(segment(source, group: false).length, 5);
    final long = '这是一个非常非常长的测试段落🙂' * 60;
    final parts = segment(long, limit: 20);
    expect(parts.expand((g) => g).join(), long);
    expect(parts.every((g) => g.join().runes.length <= 20), isTrue);
  });
  test('scheduling groups independent voices without changing script order or seeds', () {
    Line job(String voice, int seed) =>
        Line(['a'], 'qwen3tts', voice, {'voice': voice, 'seed': seed});
    final script = [
      job('A', 1),
      job('B', 2),
      job('A', 3),
      job('A', 4)..locked = true,
      job('B', 5)..params['continuation'] = 'codes',
      job('A', 6),
    ];
    expect(schedule(script).map((l) => l.params['seed']), [1, 3, 2, 5, 6]);
    expect(script.map((l) => l.params['seed']), [1, 2, 3, 4, 5, 6]);
  });
  test('one-shot context stays local to the same healthy speaker', () {
    Line make() => Line(['A.'], 'qwen3tts', 'actor', {'voice': 'one'});
    final a = make()..locked = true, b = make();
    final prior = Take('prior.wav', a.text, 4, a.params, {});
    a.takes.add(prior);
    a.choose(0);
    final result = b.assistedBy(a)!;
    expect(result['reference'], prior.path);
    expect(result['ref_text'], prior.text);
    expect(b.params.containsKey('reference'), isFalse);
    b.takes.add(Take('new.wav', b.text, 2, result, {'standalone': b.params}));
    b.restore(0);
    expect(b.params.containsKey('reference'), isFalse);
    expect(make().assistedBy(b), isNull);
    prior.meta['warning'] = 'capped';
    expect(b.assistedBy(a), isNull);
    prior.meta.clear();
    b.params['voice'] = 'another';
    expect(b.assistedBy(a), isNull);
    b.params = {'voice': 'one', 'semantic_reference': true};
    expect(b.assistedBy(a), isNull);
    b.params.remove('semantic_reference');
    a.captions = ['Changed'];
    expect(b.assistedBy(a), isNull);
  });
  test('timing uses pauses first and refuses extreme stretch', () {
    expect(fit(4, .25, 4.1).speed, 1);
    expect(fit(4, .25, 3.8).speed, closeTo(4 / 3.8, .00001));
    expect(() => fit(4, .25, 2), throwsRangeError);
    expect(stamp(rate * 3601 + rate ~/ 2), '01:00:01,500');
  });
  test('role, lock and chosen versions survive reopening', () async {
    final dir = await Directory.systemTemp.createTemp('studio-test');
    addTearDown(() => dir.delete(recursive: true));
    final script = Script(dir);
    final a = Line(['A.', ' B.'], 'q', 'A', {'seed': 123});
    final b = Line(['C.'], 'q', 'B', {'seed': 123});
    script.lines.addAll([a, b]);
    expect(() => script.merge(0), throwsStateError);
    a.takes.add(Take(p.join(dir.path, 'one.wav'), a.text, 1, {}, {}));
    a.choose(0);
    a.locked = true;
    a.assign('x', 'B', {});
    expect(() => a.splitAt(1), throwsStateError);
    script.save();
    final reopened = Script.open(script.file);
    expect(reopened.lines.first.locked, isTrue);
    expect(reopened.lines.first.role, 'A');
    expect(reopened.lines.first.take!.text, 'A. B.');
  });
  test(
    'alignment is opt-in, versioned and never replaces manual or locked cuts',
    () async {
      final dir = await Directory.systemTemp.createTemp('studio-versions');
      addTearDown(() => dir.delete(recursive: true));
      final script = Script(dir);
      final line = Line(['A.', ' B.'], 'voice', 'narrator', {});
      script.lines.add(line);
      final plan = <String, Object?>{
        'captions': [...line.captions],
        'cuts': [1.2],
        'safe': false,
      };
      line.takes.add(Take('one.wav', line.text, 3, {}, {'alignment': plan}));
      line.takes.add(Take('two.wav', line.text, 2, {}, {}));
      line.choose(0);
      expect(line.suggestedCuts, [1.2]);
      line.acceptAlignment();
      expect(line.cuts, isEmpty);
      plan['safe'] = true;
      line.locked = true;
      line.acceptAlignment();
      expect(line.cuts, isEmpty);
      line.locked = false;
      line.captions = ['A', '. B.'];
      expect(line.canAlign, isFalse);
      line.captions = ['A.', ' B.'];
      expect(line.canAlign, isTrue);
      expect(line.cuts, isEmpty);
      line.acceptAlignment();
      expect(line.cuts, [1.2]);
      expect(line.needsReview, isFalse);
      line.setCuts([1.35]);
      line.acceptAlignment();
      expect(line.cuts, [1.35]);
      line.restore(1);
      expect(line.cuts, isEmpty);
      line.setCuts([.6]);
      script.save();
      final reopened = Script.open(script.file).lines.single;
      reopened.restore(0);
      expect(reopened.cuts, [1.35]);
      reopened.restore(1);
      expect(reopened.cuts, [.6]);
      reopened.take!.meta['review'] = ['tempo'];
      expect(reopened.needsReview, isTrue);
      reopened.take!.meta['bad'] = false;
      expect(reopened.needsReview, isFalse);
      reopened.take!.meta['review'] = [];
      reopened.take!.meta['bad'] = true;
      expect(reopened.needsReview, isTrue);
    },
  );
  test('silence search and explicit sample boundaries are monotone', () {
    final data = Int16List(rate);
    data.fillRange(0, rate * 55 ~/ 100, 4000);
    data.fillRange(rate * 62 ~/ 100, rate, 4000);
    final bytes = data.buffer.asUint8List();
    final a = align(bytes, ['你', '好'], [], 1);
    expect(a.edges[1], inInclusiveRange(rate * .55, rate * .62));
    expect(a.uncertain, isFalse);
    expect(align(bytes, ['你', '好'], [.4], 1).edges, [0, 19200, 48000]);
    expect(() => align(bytes, ['你', '好'], [2], 1), throwsFormatException);
  });
  test(
    'mix and sentence exports share frame-accurate subtitle clock',
    () async {
      final dir = await Directory.systemTemp.createTemp('studio-render');
      addTearDown(() => dir.delete(recursive: true));
      final src = p.join(dir.path, 'original.wav');
      final data = Int16List.fromList(
        List.generate(rate, (i) => (sin(2 * pi * i / 240) * 5000).round()),
      );
      await wave(src, data.buffer.asUint8List());
      final first = Line(
        ['第一句。', '第二句。'],
        'a',
        'A',
        {},
        effects: {'sentence': .1, 'pause': .2},
      );
      final second = Line(['Third.'], 'b', 'B', {});
      for (final line in [first, second]) {
        line.takes.add(Take(src, line.text, 1, {}, {}));
        line.choose(0);
      }
      first.cuts = [.5];
      final result = await exportMix([first, second], dir);
      expect(await File(result.path).length(), 44 + rate * 2 * 23 ~/ 10);
      final subs = await File(p.join(dir.path, 'mix.srt')).readAsString();
      expect(subs, contains('00:00:00,600 --> 00:00:01,100'));
      expect(subs, contains('00:00:01,300 --> 00:00:02,300'));
      expect(
        await File(p.join(dir.path, '0001-A-001.wav')).length(),
        44 + rate,
      );
      final clips = await splitAudio(first, dir);
      expect(clips.map((c) => c.seconds), [.5, .5]);
      first.effects = {'target': 1.4, 'sentence': .1};
      final timed = await renderLine(first);
      expect(timed.gap, rate * 3 ~/ 10);
      first.effects = {'pitch': 2, 'speed': 1.1, 'normalize': true};
      final altered = await renderLine(first);
      expect(altered.bytes.length / (rate * 2), closeTo(1 / 1.1, .05));
      expect(await File(src).length(), 44 + rate * 2);
    },
    skip: const bool.fromEnvironment('STUDIO_AUDIO_TEST')
        ? false
        : 'Requires FFmpeg',
  );
}
