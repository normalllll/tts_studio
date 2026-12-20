import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';

/// Each unit is one engine call; captions remain individually addressable.
/// Preserve whitespace in the script, trimming only when sending and displaying.
List<List<String>> segment(
  String source, {
  int limit = 100,
  bool group = true,
  bool preserveLines = true,
}) {
  if (limit < 2) throw ArgumentError.value(limit);
  final out = <List<String>>[];
  final chars = source.characters.toList();
  var current = <String>[];
  var size = 0;
  void flush() {
    if (current.isNotEmpty) out.add(current);
    current = [];
    size = 0;
  }

  int start = 0;
  void cut(int end) {
    if (end <= start) return;
    final text = chars.sublist(start, end).join();
    final count = end - start;
    start = end;
    if (text.trim().isEmpty) {
      if (current.isNotEmpty) {
        current.last += text;
      } else if (out.isNotEmpty) {
        out.last.last += text;
      } else {
        start -= count;
      }
      return;
    }
    if (!group || size + count > limit) flush();
    current.add(text);
    size += count;
  }

  final abbreviation = RegExp(
    r'(?:^|\s)(?:mr|mrs|dr|ms|prof|vs|etc|e\.g|i\.e|(?:[a-z]\.)*[a-z])$',
    caseSensitive: false,
  );
  int soft = -1;
  const endings = '。！？!?；;…';
  for (int i = 0; i < chars.length; i++) {
    final c = chars[i];
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    final newline = c.contains('\n');
    if ('，、,:： \t'.contains(c)) soft = i + 1;
    final period =
        c == '.' &&
        (next.trim().isEmpty || '”’」』"'.contains(next)) &&
        !abbreviation.hasMatch(chars.sublist(start, i).join());
    if (newline || endings.contains(c) || period) {
      while (i + 1 < chars.length && '。！？!?…”’」』"'.contains(chars[i + 1])) {
        i++;
      }
      cut(i + 1);
      if (newline && preserveLines) flush();
    } else if (i - start + 1 >= limit) {
      cut(soft > start + limit ~/ 3 ? soft : i + 1);
    }
  }
  cut(chars.length);
  flush();
  return out;
}

class Take {
  Take(this.path, this.text, this.duration, this.params, this.meta);
  final String path, text;
  final double duration;
  final Json params, meta;
  Json toJson() => {
    'file': p.basename(path),
    'text': text,
    'duration': duration,
    'params': params,
    'meta': meta,
  };
  factory Take.read(Directory dir, Json v) {
    final name = v['file'] as String;
    if (name != p.basename(name) || !name.endsWith('.wav')) {
      throw const FormatException('Invalid take');
    }
    return Take(
      p.join(dir.path, name),
      v['text'] as String,
      (v['duration'] as num).toDouble(),
      jsonObject(v['params']),
      jsonObject(v['meta']),
    );
  }
}

class Line {
  Line(
    this.captions,
    this.engine,
    this.role,
    this.params, {
    this.effects = const {},
  });
  List<String> captions;
  String engine, role;
  Json params, effects;
  final takes = <Take>[];
  int chosen = -1;
  bool locked = false, ignored = false, selected = true;
  String? failure;
  List<double> cuts = [];
  String get text => captions.join().replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  void restore(int index) {
    final version = takes[index];
    engine = version.meta['engine'] as String? ?? engine;
    role = version.meta['role'] as String? ?? role;
    // A one-off context audition records the effective engine parameters in
    // the take, but must not silently turn it into the line's fixed style.
    params = version.meta['standalone'] is Map
        ? jsonObject(version.meta['standalone'])
        : {...version.params};
    if (version.meta['seed'] != null) params['seed'] = version.meta['seed'];
    if (version.text != text || version.meta['captionCuts'] != null) {
      final saved = jsonList(version.meta['captions'])
          .whereType<String>()
          .toList();
      captions =
          saved.join().replaceAll(RegExp(r'[\r\n]+'), ' ').trim() ==
              version.text
          ? saved
          : [version.text];
    }
    choose(index);
  }

  Take? get take => chosen < 0 ? null : takes[chosen];
  bool get stale => take != null && take!.text != text;

  /// Keep edits with their audio version. Never transfer an old cut to
  /// regenerated audio, even if the two takes have identical transcripts.
  void setCuts(List<double> points) {
    cuts = points;
    if (take == null || stale) return;
    final meta = take!.meta;
    meta['captions'] = [...captions];
    if (points.isEmpty) {
      meta.remove('captionCuts');
    } else {
      meta['captionCuts'] = [...points];
    }
  }

  List<double> _validatedCuts(Object? value) {
    final points = jsonList(value)
        .whereType<num>()
        .map((e) => e.toDouble())
        .toList();
    if (points.length != captions.length - 1 || take == null) return [];
    var last = 0.0;
    for (final t in points) {
      if (!(t > last && t < take!.duration)) return [];
      last = t;
    }
    return points;
  }

  List<double> get suggestedCuts {
    if (stale || take == null || captions.length < 2) return [];
    final plan = jsonObject(take!.meta['alignment']);
    if (jsonEncode(plan['captions']) != jsonEncode(captions)) return [];
    return _validatedCuts(plan['cuts']);
  }

  bool get canAlign =>
      !locked &&
      cuts.isEmpty &&
      take?.meta['bad'] != true &&
      take?.meta['warning'] == null &&
      suggestedCuts.isNotEmpty &&
      jsonObject(take?.meta['alignment'])['safe'] == true;

  void acceptAlignment() {
    if (canAlign) setCuts(suggestedCuts);
  }

  bool get needsReview {
    if (ignored) return false;
    return failure != null ||
        stale ||
        take?.meta['warning'] != null ||
        take?.meta['bad'] == true ||
        (take?.meta['bad'] != false &&
            jsonList(take?.meta['review']).isNotEmpty) ||
        (captions.length > 1 && cuts.isEmpty && take != null);
  }

  void choose(int i) {
    chosen = i;
    cuts = _validatedCuts(take?.meta['captionCuts']);
    ignored = false;
    failure = null;
  }

  void assign(String id, String name, Json settings) {
    if (locked) return;
    final request = {...settings}
      ..remove('_mix')
      ..remove('_preview');
    if (engine != id ||
        role != name ||
        jsonEncode(params) != jsonEncode(request)) {
      choose(-1);
    }
    engine = id;
    role = name;
    effects = jsonObject(settings['_mix']);
    params = request;
  }

  Line splitAt(int i) {
    if (locked || i <= 0 || i >= captions.length) {
      throw StateError('Invalid split');
    }
    final after = Line(
      captions.sublist(i),
      engine,
      role,
      params,
      effects: effects,
    );
    captions = captions.sublist(0, i);
    cuts = [];
    return after;
  }

  /// Only an explicit one-shot request can borrow a neighboring recording.
  /// Never propagate a previous experiment or override a fixed reference.
  Json? assistedBy(Line previous) {
    final prior = previous.take;
    if (locked ||
        engine != 'qwen3tts' ||
        previous.engine != engine ||
        previous.role != role ||
        prior == null ||
        previous.failure != null ||
        previous.stale ||
        prior.text.isEmpty ||
        prior.duration <= 0 ||
        prior.duration > 8 ||
        prior.meta['warning'] != null ||
        prior.meta.containsKey('standalone') ||
        prior.meta['bad'] == true ||
        (prior.meta['bad'] != false &&
            jsonList(prior.meta['review']).isNotEmpty) ||
        params['voice'] is! String ||
        (params['voice'] as String).trim().isEmpty ||
        params['semantic_reference'] == true ||
        prior.params['semantic_reference'] == true ||
        params['voice'] != prior.params['voice'] ||
        (params['lora_scale'] ?? 1) != (prior.params['lora_scale'] ?? 1) ||
        (params['language'] ?? 'auto') !=
            (prior.params['language'] ?? 'auto')) {
      return null;
    }
    return {
      ...params,
      'semantic_reference': true,
      'reference': prior.path,
      'ref_text': prior.text,
      'continuation': 'off',
    };
  }

  bool compatible(Line next) =>
      !locked &&
      !next.locked &&
      role == next.role &&
      engine == next.engine &&
      jsonEncode(params) == jsonEncode(next.params);
  Json toJson() => {
    'captions': captions,
    'engine': engine,
    'role': role,
    'params': params,
    'mix': effects,
    'takes': takes,
    'chosen': chosen,
    'locked': locked,
    'ignored': ignored,
    'cuts': cuts,
    'failure': failure,
  };
  factory Line.read(Directory dir, Json v) {
    final line =
        Line(
            jsonList(v['captions']).cast<String>(),
            v['engine'] as String,
            v['role'] as String,
            jsonObject(v['params']),
            effects: jsonObject(v['mix']),
          )
          ..locked = v['locked'] == true
          ..ignored = v['ignored'] == true
          ..failure = v['failure'] as String?
          ..selected = false
          ..chosen = v['chosen'] as int
          ..cuts = jsonList(v['cuts'])
              .map((x) => (x as num).toDouble())
              .toList()
          ..takes.addAll(
            jsonList(v['takes']).map((x) => Take.read(dir, jsonObject(x))),
          );
    if (line.chosen < -1 ||
        line.chosen >= line.takes.length ||
        line.captions.isEmpty) {
      throw const FormatException('Invalid line');
    }
    if (line.cuts.isNotEmpty && !line.stale) line.setCuts(line.cuts);
    return line;
  }
}

/// Stable within each adapter, without changing the script or crossing
/// dependent jobs. Each line is still its own independently seeded request.
List<Line> schedule(List<Line> jobs) {
  final result = <Line>[];
  final groups = <String, List<Line>>{};
  void flush() {
    result.addAll(groups.values.expand((g) => g));
    groups.clear();
  }

  for (final line in jobs) {
    if (line.locked) continue;
    final v = line.params;
    if (line.engine != 'qwen3tts' || (v['continuation'] ?? 'off') != 'off') {
      flush();
      result.add(line);
    } else {
      final key = jsonEncode([v['voice'], v['lora_scale']]);
      groups.putIfAbsent(key, () => []).add(line);
    }
  }
  flush();
  return result;
}

class Script {
  Script(this.folder);
  final Directory folder;
  final lines = <Line>[];
  File get file => File(p.join(folder.path, 'script.json'));
  void save() {
    folder.createSync(recursive: true);
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    temp.writeAsStringSync(
      jsonEncode({'studioScript': 1, 'lines': lines}),
      flush: true,
    );
    temp.renameSync(file.path);
  }

  static Script open(File file) {
    final data = jsonObject(jsonDecode(file.readAsStringSync()));
    if (data['studioScript'] != 1 || p.basename(file.path) != 'script.json') {
      throw const FormatException('Select script.json');
    }
    final result = Script(file.parent);
    result.lines.addAll(
      jsonList(data['lines']).map((v) => Line.read(file.parent, jsonObject(v))),
    );
    return result;
  }

  void merge(int i) {
    final line = lines[i], next = lines[i + 1];
    if (!line.compatible(next)) throw StateError('Different voices or locked');
    line.captions = [...line.captions, ...next.captions];
    line.choose(-1);
    lines.removeAt(i + 1);
  }
}

typedef Timing = ({double speed, double pause});
Timing fit(double duration, double pause, double target, {double speed = 1}) {
  if (target <= 0) return (speed: speed, pause: pause);
  // An editable gap can absorb up to two seconds before touching speech.
  final gap = (target - duration / speed).clamp(0.0, max(2.0, pause));
  final factor = duration / (target - gap);
  if (!factor.isFinite || factor / speed < .88 || factor / speed > 1.12) {
    throw RangeError(
      'Target requires ${factor.toStringAsFixed(2)}×; revise the script or regenerate (±12%).',
    );
  }
  return (speed: factor, pause: gap.toDouble());
}
