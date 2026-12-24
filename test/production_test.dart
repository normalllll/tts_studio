import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/draft.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/production/voices.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/frb_generated.dart';

/// Stands in for the signal processing: the sound of a WAV file written by
/// [wave], cut or padded to the length asked for.
class _SpeechApi implements RustLibApi {
  int? failFrom;
  var _read = 0;

  @override
  Future<Uint8List> crateApiSpeechSpeechSamples({
    required String path,
    required bool evenLevel,
  }) async {
    if (failFrom case final first? when _read++ >= first) {
      throw const Problem(code: ProblemCode.audioUnreadable, detail: 'take');
    }
    return (await File(path).readAsBytes()).sublist(44);
  }

  @override
  Future<Uint8List?> crateApiSpeechFitSpeech({
    required List<int> samples,
    required int frames,
    required double pitch,
  }) async => Uint8List(frames * 2)..setAll(0, samples.take(frames * 2));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _SpeechApi api;
  setUp(() => RustLib.initMock(api: api = _SpeechApi()));
  tearDown(RustLib.dispose);

  test('mixed language groups retain source characters and quoted stops', () {
    const source = 'Dr. Chen measured 3.14 kg. Next?\n「本当？」真的！\n再试试。';
    final groups = segment(source);
    expect(groups.expand((g) => g).join(), source);
    expect(groups, [
      ['Dr. Chen measured 3.14 kg.', ' Next?\n'],
      ['「本当？」', '真的！\n'],
      ['再试试。'],
    ]);
    expect(segment(source, group: false).length, 5);
    final long = '这是一个非常非常长的测试段落🙂' * 60;
    final parts = segment(long, limit: 20);
    expect(parts.expand((g) => g).join(), long);
    expect(parts.every((g) => g.join().runes.length <= 20), isTrue);
  });
  test('segmentation respects language and engine limits', () {
    const source = '  Dr. Lin: 3.14 kg. OK?\r\nYes!\r\n\r\n「大丈夫？」大丈夫です。';
    final groups = segment(source, preserveLines: false);
    expect(groups.map(spoken), ['Dr. Lin: 3.14 kg. OK? Yes!', '「大丈夫？」大丈夫です。']);
    expect(groups.expand((g) => g).join(), source);
    // Sentences of one line share a segment up to the limit, whatever they end
    // with; each stays a caption of its own.
    const line = '有人吗？我来取一封信。';
    expect(segment(line, limit: 11), [
      ['有人吗？', '我来取一封信。'],
    ]);
    expect(segment(line, limit: 10), [
      ['有人吗？'],
      ['我来取一封信。'],
    ]);
    expect(segment(line, group: false), hasLength(2));
    expect(
      parseScript(
        '林晚：$line\n周伯：你来得早。',
        limit: 100,
        labels: true,
      ).map((unit) => (unit.role, unit.captions.length)),
      [('林晚', 2), ('周伯', 1)],
    );
    expect(
      segment('重量大约为3.14159千克', limit: 8).map(spoken),
      contains('3.14159千'),
    );
    final raw = "${'👩‍💻日本語 and 中文，没有标点的文本' * 200}。";
    for (final size in [20, 37, 100]) {
      final parts = segment(raw, limit: size);
      expect(parts.expand((g) => g).join(), raw);
      expect(parts.every((g) => spoken(g).runes.length <= size), true);
      expect(parts.any((g) => g.join().endsWith('‍')), false);
    }
    expect(requestLimit('qwen3tts', {'chunk_chars': 100}, maximum: 40), 40);
    expect(requestLimit('qwen3tts', {'chunk_chars': 80}, maximum: 5000), 80);
    expect(requestLimit('other', {}, maximum: 90), 90);
  });

  test('reflow respects fences and restores only pending unlocked work', () {
    final dir = Directory.systemTemp.createTempSync('studio-p0');
    addTearDown(() => dir.deleteSync(recursive: true));
    final script = Script(dir);
    final first = Line(['长期项目。' * 15], 'qwen3tts', 'A', {'chunk_chars': 20})
      ..boundaryAfter = true
      ..sceneStart = true;
    final second = Line(['另一段。'], first.engine, first.role, first.params)
      ..pending = true;
    script.lines.addAll([first, second]);
    expect(() => script.merge(0), throwsStateError);
    expect(first.fits(), false);
    final text = first.text;
    script.reflow(0, 20);
    expect(
      script.lines.take(script.lines.length - 1).map((l) => l.text).join(),
      text,
    );
    expect(script.lines.every((l) => l.fits()), true);
    expect(script.lines.first.sceneStart, true);
    expect(script.lines[script.lines.length - 2].boundaryAfter, true);
    expect(script.lines.last, same(second));
    first.pending = true;
    script.lines[1]
      ..locked = true
      ..pending = true;
    script.save();
    final loaded = Script.open(script.file);
    expect(loaded.remaining.map((l) => l.text), [first.text, second.text]);
    expect(loaded.lines[loaded.lines.length - 2].boundaryAfter, true);
    expect(() => loaded.reflow(1, 5), throwsStateError);
  });
  test('labelled dialogue assigns presets without replacing role names', () {
    const text =
        '旁白：出发。\r\nCoco: Wait!\r\nSherry：几点？\nCoco: 12:30\nhttps://example.com';
    expect(
      parseScript(text, limit: 60).first.captions.first,
      startsWith('旁白：'),
    );
    final parts = parseScript(
      text,
      limit: 60,
      labels: true,
      preserveLines: false,
    );
    expect(parts.map((part) => part.role), ['旁白', 'Coco', 'Sherry', 'Coco']);
    expect(spoken(parts.last.captions), '12:30 https://example.com');
    final line = Line(parts[1].captions, 'q', 'Coco', {})..namedRole = true;
    line.assign('q', 'style', {'voice': 'C'});
    expect(line.role, 'Coco');
    expect(line.params['voice'], 'C');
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
  Script makeProject() {
    final dir = Directory.systemTemp.createTempSync('studio-context');
    addTearDown(() => dir.deleteSync(recursive: true));
    final project = Script(dir)..continuation = 'codes';
    for (final text in [
      '今天去公园散步。',
      '明天去公园散步。',
      '后天去公园散步。',
      '每天去公园散步。',
      '晚上去公园散步。',
    ]) {
      project.lines.add(
        Line(
          [text],
          'qwen3tts',
          'Coco',
          {
            'voice': 'trained',
            'semantic_reference': true,
            'reference': 'style.wav',
            'ref_text': '我来啦！',
            'language': 'chinese',
          },
        ),
      );
    }
    return project;
  }

  Future<void> generate(Script project, int i, {double duration = 3}) async {
    final line = project.lines[i];
    final file = File(
      p.join(project.folder.path, '$i-${line.takes.length}.wav'),
    );
    file.writeAsBytesSync([i, line.takes.length]);
    final ctx = await project.contextFor(i);
    await project.record(
      i,
      Take(
        file.path,
        line.text,
        duration,
        {...line.params},
        {
          'context_scope': 'A',
          '_codec': 'frame-$i',
          'context_used': ctx?['previous'] == null ? 'none' : ctx!['mode'],
        },
      ),
    );
  }

  test(
    'a selected redo leaves locked neighbours and their audio intact',
    () async {
      final project = makeProject();
      for (var i = 0; i < 3; i++) {
        await generate(project, i);
      }
      final a = project.lines.first..locked = true;
      final b = project.lines[1], c = project.lines[2]..locked = true;
      final pinned = jsonEncode([a, c]);
      expect(project.queue([c, b, a], byVoice: true), [b]);
      expect(project.queue([project.lines.last, b], byVoice: true), [
        b,
        project.lines.last,
      ]);
      final codes = (await project.contextFor(1))!['previous'] as Map;
      expect(codes['codes'], 'frame-0');
      expect(codes.containsKey('audio'), false);
      project.continuation = 'audio';
      final recording = (await project.contextFor(1))!['previous'] as Map;
      expect(recording['audio'], a.take!.path);
      expect(recording.containsKey('codes'), false);
      await generate(project, 1);
      expect(b.take!.params['reference'], 'style.wav');
      expect(b.take!.params['ref_text'], '我来啦！');
      expect(b.take!.params.containsKey('_project_context'), false);
      expect(project.seams(1), ['#1 → #2', '#2 → #3']);
      expect(project.brokenLink(2), true);
      expect(project.review(2), true);
      expect((await project.contextFor(3))!['previous'], isNull);
      expect(jsonEncode([a, c]), pinned);
      expect(File(c.take!.path).readAsBytesSync(), [2, 0]);
      b.restore(0);
      expect(project.brokenLink(2), false);
      expect(project.seams(1), isEmpty);
      project.save();
      final again = Script.open(project.file);
      expect(again.continuation, 'audio');
      expect(again.linked(2), true);
      expect((await again.contextFor(1))!['previous'], isNotNull);
      again.lines.insert(0, again.lines.removeAt(1));
      expect(again.brokenLink(0), true);
      expect(again.lines.first.takes.length, 2);
    },
  );

  test(
    'context clears on boundaries, changed inputs and invalid recordings',
    () async {
      final project = makeProject();
      await generate(project, 0);
      final a = project.lines.first, b = project.lines[1];
      Future<void> reset() async =>
          expect((await project.contextFor(1))!['previous'], isNull);
      expect(
        (await project.contextFor(1, independent: true))!['previous'],
        isNull,
      );
      b.sceneStart = true;
      await reset();
      project.save();
      expect(Script.open(project.file).lines[1].sceneStart, true);
      b.sceneStart = false;
      b.role = 'Different';
      await reset();
      b.role = a.role;
      a.failure = 'interrupted';
      await reset();
      a.failure = null;
      final text = a.text;
      a.captions = ['edited'];
      await reset();
      a.captions = ['$text\n\n'];
      await reset();
      a.captions = [text];
      final meta = a.take!.meta;
      meta['warning'] = 'capped';
      await reset();
      meta.remove('warning');
      meta['review'] = ['pitch'];
      await reset();
      meta['bad'] = false;
      expect((await project.contextFor(1))!['previous'], isNotNull);
      meta['bad'] = true;
      await reset();
      meta.remove('bad');
      meta.remove('review');
      meta['_codec'] = 'wrong';
      await reset();
      meta['_codec'] = 'frame-0';
      File(a.take!.path).writeAsBytesSync([1, 2]);
      await reset();
      await generate(project, 0, duration: 8.01);
      await reset();
      project.continuation = 'off';
      expect(await project.contextFor(1), isNull);
      expect(segment('标题。\n\n新场景。', preserveLines: false).length, 2);
    },
  );

  test('sustained acceleration stops the next inheritance', () async {
    final project = makeProject();
    for (var i = 0; i < 4; i++) {
      await generate(project, i, duration: i < 2 ? 3 : 2);
    }
    expect(project.lines[3].take!.meta['accelerating'], true);
    expect(project.review(3), true);
    expect((await project.contextFor(4))!['previous'], isNull);
  });

  test('timing uses pauses first and refuses extreme stretch', () {
    expect(fit(4, .25, 4.1).speed, 1);
    expect(fit(4, .25, 3.8).speed, closeTo(4 / 3.8, .00001));
    expect(() => fit(4, .25, 2), throwsRangeError);
    expect(stamp(rate * 3601 + rate ~/ 2), '01:00:01,500');
  });
  test(
    'fit shortens pauses before adjusting speech, unless gaps are protected',
    () {
      final fx = {'sentence': .3, 'pause': .4, 'target': 4.2};
      final flexible = lineTiming(4, fx, 3, last: false);
      expect(flexible.pause, 0);
      expect(flexible.sentence, closeTo(.1, .0001));
      expect(flexible.speed, 1);
      expect(
        () => lineTiming(4, {...fx, 'lockGaps': true}, 3, last: false),
        throwsRangeError,
      );
      final end = lineTiming(4, {'target': 4.2}, 1, last: true);
      expect(end.pause, 0);
      expect(end.speed, closeTo(4 / 4.2, .00001));
      expect(
        () => lineTiming(1, {'target': 2}, 1, last: true),
        throwsRangeError,
      );
    },
  );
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
  test('a merged segment is followed by the pause of its last part', () {
    final script = Script(Directory('unused'));
    script.lines.addAll([
      Line(['A.'], 'q', 'A', {})..effects = {'gain': 2, 'pause': 0},
      Line([' B.'], 'q', 'A', {})..effects = {'pause': .6},
      Line(['C.'], 'q', 'A', {}),
    ]);
    script.merge(0);
    expect(script.lines.first.effects, {'gain': 2, 'pause': .6});
    script.merge(0);
    expect(script.lines.first.effects, {'gain': 2});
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
      first.effects = {
        'target': .96,
        'sentence': .02,
        'pause': .01,
        'lockGaps': true,
      };
      expect(timeline([first, second]), [0, 46080, 94080]);
      second.captions = ['different'];
      expect(timeline([first, second]), [0, 46080]);
      second.captions = ['Third.'];
      final revised = Directory(p.join(dir.path, 'revised'));
      await exportMix([first, second], revised);
      expect(
        File(p.join(revised.path, 'mix.wav')).lengthSync(),
        44 + rate * 2 * 196 ~/ 100,
      );
      expect(
        File(p.join(revised.path, '0001-A-001.wav')).lengthSync(),
        44 + rate * 2 * 465 ~/ 1000,
      );
      final cues = File(p.join(revised.path, 'mix.srt')).readAsStringSync();
      expect(cues, contains('00:00:00,485 --> 00:00:00,950'));
      expect(cues, contains('00:00:00,960 --> 00:00:01,960'));
      expect(first.cuts, [.5]);
      final longer = Line(['first', 'middle', 'last'], 'q', 'A', {})
        ..takes.add(first.take!)
        ..chosen = 0
        ..cuts = [.2, .75];
      final pair = await splitAudio(longer, dir, at: 2);
      expect(pair.map((clip) => clip.seconds), [.75, .25]);
    },
  );

  test('an unfinished export removes only what it wrote', () async {
    final dir = await Directory.systemTemp.createTemp('studio-export');
    addTearDown(() => dir.delete(recursive: true));
    final src = p.join(dir.path, 'original.wav');
    await wave(src, Uint8List(rate * 2));
    final lines = [
      for (final id in ['a', 'b'])
        Line(['One.', 'Two.'], id, 'A', {})
          ..takes.add(Take(src, 'One.Two.', 1, {}, {}))
          ..choose(0)
          ..cuts = [.5],
    ];
    List<String> left() => [
      for (final entry in dir.listSync(recursive: true))
        p.relative(entry.path, from: dir.path).replaceAll(r'\', '/'),
    ]..sort();

    // Stopped after the first segment.
    var asked = 0;
    final target = Directory(p.join(dir.path, 'exports', 'today'));
    await expectLater(
      exportMix(lines, target, cancelled: () => asked++ > 0),
      throwsA(isA<ExportCancelled>()),
    );
    expect(asked, 2);
    expect(left(), ['original.wav']);

    // The folder for exports was there before.
    target.parent.createSync();
    api.failFrom = 1;
    await expectLater(exportMix(lines, target), throwsA(isA<UserMessage>()));
    expect(left(), ['exports', 'original.wav']);
    api.failFrom = null;

    // A file cannot be written, next to files of someone else.
    target.createSync();
    File(p.join(target.path, 'notes.txt')).createSync();
    Directory(p.join(target.path, '0002-A.wav')).createSync();
    await expectLater(
      exportMix(lines, target),
      throwsA(isA<FileSystemException>()),
    );
    expect(left(), [
      'exports',
      'exports/today',
      'exports/today/0002-A.wav',
      'exports/today/notes.txt',
      'original.wav',
    ]);

    final done = Directory(p.join(dir.path, 'exports', 'done'));
    await exportMix(lines, done);
    expect(done.listSync(), hasLength(8));
  });

  test('only real doubts need review, an estimated boundary does not', () {
    Line line(Json meta) {
      final line = Line(['One.', ' Two.'], 'test', 'A', {});
      line.takes.add(Take('one.wav', line.text, 3, {}, meta));
      return line..choose(0);
    }

    final estimated = line({});
    expect((estimated.estimatedCuts, estimated.needsReview), (true, false));
    final flagged = line({
      'review': ['clip'],
      'report': {
        'findings': [
          {'kind': 'clip', 'start': 1.0},
        ],
      },
    });
    expect(flagged.needsReview, isTrue);
    flagged.ignored = true;
    expect(flagged.needsReview, isFalse);
  });

  test('edits reach the line only when applied, and must fit the take', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final line = Line(['One.', ' Two.'], 'test', 'A', {});
    line.takes.add(Take('one.wav', line.text, 3, {}, {}));
    line.choose(0);
    final draft = SegmentDraft(line);
    addTearDown(draft.dispose);
    expect(draft.dirty, isFalse);

    draft
      ..setEffect('speed', 1.1)
      ..setCut(draft.fields.first, 1.5);
    expect(draft.dirty, isTrue);
    expect(line.effects, isEmpty);
    expect(line.cuts, isEmpty);
    draft.apply(last: true);
    expect(line.effects, {'speed': 1.1});
    expect(line.cuts, [1.5]);
    expect(draft.dirty, isFalse);

    // Back at the default is no edit.
    draft
      ..setEffect('pitch', 2)
      ..setEffect('pitch', 0);
    expect(draft.dirty, isFalse);

    draft.setCut(draft.fields.first, 9);
    expect(() => draft.apply(last: true), throwsA(isA<UserMessage>()));
    expect(line.cuts, [1.5]);
    draft.reset();

    // A typed line break starts a caption; other words leave the take behind.
    draft.fields.last.controller.text = 'Two\nThree.';
    expect(draft.texts, ['One.', 'Two', 'Three.']);
    draft.apply(last: true);
    expect(line.captions, ['One.', ' Two', ' Three.']);
    expect(line.done, isFalse);
    expect(line.takes, hasLength(1));
  });

  test('a project keeps its given name and falls back to its folder', () {
    final dir = Directory.systemTemp.createTempSync('studio-name');
    addTearDown(() => dir.deleteSync(recursive: true));
    final script = Script(dir)..lines.add(Line(['One.'], 'test', 'A', {}));
    script.save();
    expect(Script.open(script.file).title, p.basename(dir.path));
    script
      ..name = 'Rain'
      ..save();
    expect(Script.open(script.file).title, 'Rain');
  });

  test('a deleted reference is named before an engine is asked', () {
    final file = File('engines/qwen3tts/params.json');
    final form = EngineDescription.fromJson(
      jsonDecode(file.readAsStringSync()),
    );
    expect(missingAsset(form, {'reference': file.absolute.path}), isNull);
    expect(missingAsset(form, {'reference': ''}), isNull);
    expect(
      missingAsset(form, {'reference': 'no/such/clip.wav'}),
      contains('no/such/clip.wav'),
    );
  });
}
