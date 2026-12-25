import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';

final _sceneBreak = RegExp(r'\n[ \t\r]*\n\s*$');

/// Keep the source, including indentation and CRLF, in the caption map.
/// Only normalized spoken text is subject to the engine's character budget.
String spoken(Iterable<String> captions) =>
    captions.join().replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

int requestLimit(String engine, Json params, {int? maximum}) {
  final cap = maximum ?? 5000;
  if (engine != 'qwen3tts') return cap;
  return min(cap, (params['chunk_chars'] as num?)?.toInt() ?? 120);
}

List<List<String>> segment(
  String source, {
  int limit = 100,
  bool group = true,
  bool preserveLines = true,
}) {
  if (limit < 1) throw ArgumentError.value(limit);
  final out = <List<String>>[];
  var current = <String>[];
  void flush() {
    if (current.isNotEmpty) out.add(current);
    current = [];
  }

  final chars = source.characters.toList();
  const stops = '。！？!?；;…';
  const closing = '。！？!?；;….”’」』"）》】)]';
  final shortWord = RegExp(
    r'(?:^|[^a-z.])(?:mr|mrs|dr|ms|prof|sr|jr|vs|etc|e\.g|i\.e|(?:[a-z]\.)+[a-z])$',
    caseSensitive: false,
  );
  final digit = RegExp('[0-9]');
  final numeric = RegExp(r'[0-9.,]');
  bool endsPeriod(int i) {
    final next = i + 1 < chars.length ? chars[i + 1] : '';
    if (next.isNotEmpty && next.trim().isNotEmpty && !closing.contains(next)) {
      return false;
    }
    if (next == '.') return false;
    return !shortWord.hasMatch(chars.sublist(max(0, i - 18), i).join());
  }

  int start = 0;
  while (start < chars.length) {
    int i = start, size = 0, phrase = -1, space = -1;
    var paragraph = false;
    while (i < chars.length) {
      final c = chars[i];
      if (c.contains('\n')) {
        i++;
        paragraph = preserveLines;
        break;
      }
      final cost = c.runes.length;
      if (size + cost > limit && i > start) {
        final third = start + (i - start) ~/ 3;
        if (phrase > third) {
          i = phrase;
        } else if (space > third) {
          i = space;
        } else if (digit.hasMatch(c) || c == '.' || c == ',') {
          // Prefer a boundary before a number to reading half a decimal.
          var token = i;
          while (token > start && numeric.hasMatch(chars[token - 1])) {
            token--;
          }
          if (token > start) i = token;
        } else if (closing.contains(c) && i > start + 1) {
          i--;
        }
        break;
      }
      size += cost;
      final end = stops.contains(c) || (c == '.' && endsPeriod(i));
      if ('，、,:：—'.contains(c) &&
          !(i > 0 &&
              i + 1 < chars.length &&
              digit.hasMatch(chars[i - 1]) &&
              digit.hasMatch(chars[i + 1]))) {
        phrase = i + 1;
      }
      if (c.trim().isEmpty) space = i + 1;
      i++;
      if (end) {
        while (i < chars.length &&
            closing.contains(chars[i]) &&
            size + chars[i].runes.length <= limit) {
          size += chars[i++].runes.length;
        }
        break;
      }
    }
    final part = chars.sublist(start, i).join();
    if (part.trim().isEmpty) {
      if (current.isNotEmpty) {
        current.last += part;
        if (paragraph || _sceneBreak.hasMatch(current.last)) flush();
      } else if (out.isNotEmpty) {
        out.last.last += part;
      } else {
        // Leading indentation belongs to the first spoken caption.
        start = i;
        continue;
      }
    } else {
      final caption = out.isEmpty && current.isEmpty
          ? chars.sublist(0, i).join()
          : part;
      if (!group || spoken([...current, caption]).runes.length > limit) flush();
      current.add(caption);
      if (!group || paragraph) flush();
    }
    start = i;
  }
  flush();
  return out;
}

typedef ScriptUnit = ({String? role, List<String> captions});

/// Labels are opt-in so colons in ordinary prose remain spoken.
List<ScriptUnit> parseScript(
  String source, {
  required int limit,
  bool group = true,
  bool preserveLines = true,
  bool labels = false,
}) {
  final parts = <ScriptUnit>[];
  void append(String? role, String text) {
    for (final captions in segment(
      text,
      limit: limit,
      group: group,
      preserveLines: preserveLines,
    )) {
      parts.add((role: role, captions: captions));
    }
  }

  int start = 0;
  String? role;
  if (labels) {
    final pattern = RegExp(
      r'^[ \t]*([\p{L}][\p{L}\p{M}\p{N} \t·_.-]{0,39})[：:](?!//)[ \t]*(?=\S)',
      unicode: true,
      multiLine: true,
    );
    for (final match in pattern.allMatches(source)) {
      append(role, source.substring(start, match.start));
      role = match.group(1)!.trim();
      start = match.end;
    }
  }
  append(role, source.substring(start));
  return parts;
}

class Take {
  Take(this.path, this.text, this.duration, this.params, this.meta);
  final String path, text;
  final double duration;
  final Json params, meta;
  String get name => p.basename(path);
  String? get parent => meta['context_parent'] as String?;
  bool get healthy =>
      duration > 0 &&
      duration <= 8 &&
      text.isNotEmpty &&
      meta['warning'] == null &&
      !meta.containsKey('standalone') &&
      meta['bad'] != true &&
      (meta['bad'] == false ||
          (jsonList(meta['review']).isEmpty && meta['accelerating'] != true));

  // Bind codes to this version, not just its file name. Moving a project
  // preserves the binding; replacing the WAV or editing the transcript does not.
  Future<String?> fingerprint() async {
    try {
      final file = File(path);
      if (await file.length() > 2 * 1024 * 1024) return null;
      return sha256.convert([
        ...utf8.encode(
          jsonEncode([text, meta['context_scope'], meta['_codec']]),
        ),
        ...await file.readAsBytes(),
      ]).toString();
    } on FileSystemException {
      return null;
    }
  }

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
  String? style;
  Json params, effects;
  final takes = <Take>[];
  int chosen = -1;
  bool locked = false, selected = true;
  bool _ignoredWithoutTake = false;
  bool get ignored =>
      take == null ? _ignoredWithoutTake : take!.meta['ignored'] == true;
  set ignored(bool value) {
    if (take == null) {
      _ignoredWithoutTake = value;
    } else if (value) {
      take!.meta['ignored'] = true;
    } else {
      take!.meta.remove('ignored');
    }
  }

  String? failure;
  bool namedRole = false;
  bool sceneStart = false, boundaryAfter = false, pending = false;
  int limit({int? maximum}) => requestLimit(engine, params, maximum: maximum);
  bool fits({int? maximum}) => text.runes.length <= limit(maximum: maximum);
  List<double> cuts = [];
  String get text => spoken(captions);
  void restore(int index) {
    final version = takes[index];
    engine = version.meta['engine'] as String? ?? engine;
    role = version.meta['role'] as String? ?? role;
    style = version.meta['style'] as String?;
    // A one-off context audition records the effective engine parameters in
    // the take, but must not silently turn it into the line's fixed style.
    params = version.meta['standalone'] is Map
        ? jsonObject(version.meta['standalone'])
        : {...version.params};
    if (version.meta['seed'] != null) params['seed'] = version.meta['seed'];
    if (version.text != text || version.meta['captions'] != null) {
      final saved = jsonList(version.meta['captions'])
          .whereType<String>()
          .toList();
      captions =
          saved.join().replaceAll(RegExp(r'[\r\n]+'), ' ').trim() ==
              version.text
          ? saved
          : [version.text];
    }
    pending = false;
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

  /// Has a recording of its current text.
  bool get done => take != null && !stale;

  /// Caption boundaries nobody confirmed; the export guesses them.
  bool get estimatedCuts => captions.length > 1 && cuts.isEmpty;

  /// Something about the current recording to listen to. Estimated caption
  /// boundaries are no doubt about the recording, and a line without a
  /// recording is unfinished rather than doubtful.
  bool get needsReview {
    if (ignored || !done) return false;
    final meta = take!.meta;
    return failure != null ||
        meta['warning'] != null ||
        meta['bad'] == true ||
        (meta['bad'] != false &&
            (meta['accelerating'] == true ||
                jsonList(meta['review']).isNotEmpty));
  }

  void choose(int i) {
    chosen = i;
    cuts = _validatedCuts(take?.meta['captionCuts']);
    _ignoredWithoutTake = false;
    failure = null;
  }

  void assign(String id, String name, Json settings) {
    if (locked) return;
    if (settings['_role'] case final String actor
        when actor.trim().isNotEmpty) {
      name = actor.trim();
    }
    if (namedRole) name = role;
    final request = engineValues(cleanStyle(id, settings));
    if (engine != id ||
        role != name ||
        jsonEncode(params) != jsonEncode(request)) {
      choose(-1);
      pending = false;
    }
    engine = id;
    role = name;
    style = settings['_style'] as String?;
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
    after.namedRole = namedRole;
    after.style = style;
    after.boundaryAfter = boundaryAfter;
    boundaryAfter = false;
    pending = false;
    captions = captions.sublist(0, i);
    cuts = [];
    return after;
  }

  /// Only an explicit one-shot request can borrow a neighboring recording.
  /// Never propagate a previous experiment or override a fixed reference.
  Json? assistedBy(Line previous) {
    final prior = previous.take;
    if (locked ||
        sceneStart ||
        previous.sceneEnd ||
        engine != 'qwen3tts' ||
        previous.engine != engine ||
        previous.role != role ||
        prior == null ||
        previous.failure != null ||
        previous.stale ||
        !prior.healthy ||
        prior.parent != null ||
        params['lora'] is! String ||
        (params['lora'] as String).trim().isEmpty ||
        params['semantic_reference'] == true ||
        prior.params['semantic_reference'] == true ||
        params['lora'] != prior.params['lora'] ||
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

  bool get sceneEnd => _sceneBreak.hasMatch(captions.last);

  bool compatible(Line next) =>
      !boundaryAfter &&
      !next.sceneStart &&
      !sceneEnd &&
      !locked &&
      !next.locked &&
      role == next.role &&
      style == next.style &&
      engine == next.engine &&
      jsonEncode(params) == jsonEncode(next.params);
  Json toJson() => {
    'captions': captions,
    'engine': engine,
    'role': role,
    'params': params,
    'mix': effects,
    if (style != null) 'style': style,
    'takes': takes,
    'chosen': chosen,
    'locked': locked,
    if (namedRole) 'namedRole': true,
    if (sceneStart) 'sceneStart': true,
    if (pending) 'pending': true,
    if (boundaryAfter) 'boundaryAfter': true,
    if (take == null && ignored) 'ignored': true,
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
          ..style = v['style'] as String?
          ..namedRole = v['namedRole'] == true
          ..sceneStart = v['sceneStart'] == true
          ..boundaryAfter = v['boundaryAfter'] == true
          ..pending = v['pending'] == true && v['locked'] != true
          ..locked = v['locked'] == true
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
    if (v['ignored'] == true) line.ignored = true;
    if (line.cuts.isNotEmpty && !line.stale) line.setCuts(line.cuts);
    return line;
  }
}

/// Lines of one engine together, so a computer that holds a single engine in
/// memory loads each only once. The engine named [first] starts, then the order
/// of the script. A line borrows context only from its neighbour on the same
/// engine, whose order stays.
List<Line> byEngine(List<Line> jobs, {String? first}) {
  final groups = <String, List<Line>>{};
  for (final line in jobs) {
    groups.putIfAbsent(line.engine, () => []).add(line);
  }
  return [
    ...?groups.remove(first),
    for (final group in groups.values) ...group,
  ];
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
      final key = jsonEncode([v['lora'], v['lora_scale']]);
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
  String continuation = 'off';

  /// The name the user sees; projects without one go by their folder.
  String? name;
  String get title => name ?? p.basename(folder.path);

  List<Line> queue(Iterable<Line> jobs, {bool byLora = false}) {
    final requested = jobs.toSet();
    final ordered = lines
        .where((l) => !l.locked && requested.contains(l))
        .toList();
    return byLora && continuation == 'off' ? schedule(ordered) : ordered;
  }

  bool linked(int i) =>
      i > 0 &&
      lines[i].take?.parent != null &&
      lines[i].take!.parent == lines[i - 1].take?.name &&
      !lines[i].sceneStart &&
      !lines[i - 1].sceneEnd &&
      !lines[i - 1].stale &&
      lines[i - 1].failure == null &&
      lines[i].role == lines[i - 1].role &&
      lines[i].take!.meta['context_scope'] ==
          lines[i - 1].take?.meta['context_scope'];

  bool brokenLink(int i) => lines[i].take?.parent != null && !linked(i);

  // Seam markers live on the new version. Do not edit its (possibly locked)
  // neighbours. Auditioning a different version recomputes the visible seams.
  List<String> seams(int i) {
    final take = lines[i].take;
    if (take == null) return [];
    final before = i > 0 ? lines[i - 1].take?.name : null;
    final after = i + 1 < lines.length ? lines[i + 1].take?.name : null;
    return [
      if (i > 0 &&
          (brokenLink(i) ||
              (before != null && take.meta['listenBefore'] == before)))
        '#$i → #${i + 1}',
      if (after != null && take.meta['listenAfter'] == after)
        '#${i + 1} → #${i + 2}',
    ];
  }

  bool review(int i) =>
      lines[i].needsReview ||
      (!lines[i].ignored &&
          lines[i].done &&
          (seams(i).isNotEmpty || brokenLink(i)));

  Future<Json?> contextFor(int i, {bool independent = false}) async {
    final line = lines[i];
    if (continuation == 'off' || line.engine != 'qwen3tts' || line.locked) {
      return null;
    }
    final context = <String, Object?>{'mode': continuation};
    if (independent || i == 0 || line.sceneStart) return context;
    final prev = lines[i - 1], take = prev.take;
    if (take == null ||
        prev.engine != line.engine ||
        prev.role != line.role ||
        prev.sceneEnd ||
        prev.failure != null ||
        prev.stale ||
        !take.healthy ||
        brokenLink(i - 1) ||
        (linked(i - 1) && !lines[i - 2].take!.healthy) ||
        take.meta['context_scope'] is! String ||
        take.meta['_codec'] is! String ||
        take.meta['binding'] == null ||
        take.meta['binding'] != await take.fingerprint()) {
      return context;
    }
    // The engine additionally checks the loaded model, LoRA revision, scale,
    // language and actual fixed audio + transcript, including in-place edits.
    context['previous'] = {
      'scope': take.meta['context_scope'],
      'text': take.text,
      if (continuation == 'codes')
        'codes': take.meta['_codec']
      else
        'audio': File(take.path).absolute.path,
    };
    return context;
  }

  Future<void> record(int i, Take take) async {
    final line = lines[i];
    if (line.locked) throw StateError('Cannot replace a locked take');
    final meta = take.meta;
    if (line.take != null) {
      if (i > 0) meta['listenBefore'] = lines[i - 1].take?.name;
      if (i + 1 < lines.length) meta['listenAfter'] = lines[i + 1].take?.name;
    }
    if (meta['context_used'] == 'audio' || meta['context_used'] == 'codes') {
      meta['context_parent'] = lines[i - 1].take!.name;
    }
    if (meta['_codec'] != null) meta['binding'] = await take.fingerprint();
    line.takes.add(take);
    line.choose(line.takes.length - 1);
    if (linked(i)) {
      final rates = <double>[];
      for (var j = i; ; j--) {
        final v = lines[j].take!;
        final n = v.text
            .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '')
            .runes
            .length;
        if (n < 6 || v.duration <= 0) break;
        rates.add(n / v.duration);
        if (!linked(j) || rates.length == 6) break;
      }
      if (rates.length >= 4 &&
          min(rates[0], rates[1]) >
              1.35 * (rates.last + rates[rates.length - 2]) / 2) {
        meta['accelerating'] = true;
      }
    }
  }

  File get file => File(p.join(folder.path, 'script.json'));
  void save() {
    folder.createSync(recursive: true);
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    temp.writeAsStringSync(
      jsonEncode({
        'studioScript': 1,
        'name': ?name,
        'continuation': continuation,
        'lines': lines,
      }),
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
    if (const ['codes', 'audio'].contains(data['continuation'])) {
      result.continuation = data['continuation'] as String;
    }
    if (data['name'] case final String name when name.trim().isNotEmpty) {
      result.name = name;
    }
    result.lines.addAll(
      jsonList(data['lines']).map((v) => Line.read(file.parent, jsonObject(v))),
    );
    return result;
  }

  List<Line> get remaining =>
      lines.where((l) => l.pending && !l.locked).toList();

  /// Explicit reflow affects this unit only. The existing take list stays
  /// available on the first unit, and the outer scene and end fences survive.
  void reflow(int index, int limit) {
    final line = lines[index];
    if (line.locked) throw StateError('Locked unit');
    final pieces = segment(line.captions.join(), limit: limit);
    if (pieces.length < 2) return;
    final last = line.boundaryAfter;
    final oldEffects = line.effects;
    final units = [
      line,
      for (final part in pieces.skip(1))
        Line(part, line.engine, line.role, {...line.params})
          ..selected = line.selected,
    ];
    line.captions = pieces.first;
    line.pending = false;
    line.choose(-1);
    for (final unit in units) {
      unit.namedRole = line.namedRole;
      unit.style = line.style;
      unit.boundaryAfter = unit == units.last && last;
      unit.effects = {...oldEffects}..remove('target');
    }
    lines.insertAll(index + 1, units.skip(1));
  }

  void merge(int i) {
    final line = lines[i], next = lines[i + 1];
    if (!line.compatible(next)) {
      throw StateError('Different settings or locked');
    }
    line.captions = [...line.captions, ...next.captions];
    line.boundaryAfter = next.boundaryAfter;
    line.effects = {
      ...{...line.effects}..remove('pause'),
      'pause': ?next.effects['pause'],
    };
    line.pending = false;
    line.choose(-1);
    lines.removeAt(i + 1);
  }
}

typedef Timing = ({double speed, double pause});
Timing fit(
  double duration,
  double pause,
  double target, {
  double speed = 1,
  bool allowPause = true,
}) {
  if (target <= 0) return (speed: speed, pause: pause);
  // An editable gap can absorb up to two seconds before touching speech.
  final gap = allowPause
      ? (target - duration / speed).clamp(0.0, max(2.0, pause))
      : 0.0;
  final factor = duration / (target - gap);
  if (!factor.isFinite || factor / speed < .88 || factor / speed > 1.12) {
    throw RangeError(
      'Target requires ${factor.toStringAsFixed(2)}×; revise the script or regenerate (±12%).',
    );
  }
  return (speed: factor, pause: gap.toDouble());
}
