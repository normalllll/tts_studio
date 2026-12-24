import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';

/// One worker process per batch, so large optional models are unloaded before
/// switching from analysis to Studio inference.
Future<Object?> runLab(String python, Json request) async {
  if (!File(python).existsSync()) {
    throw UserMessage(t.production.workerFailed);
  }
  final script = await rootBundle.loadString('assets/studio_lab.py');
  final process = await Process.start(
    python,
    ['-X', 'utf8', '-c', script],
    environment: {'PYTHONUTF8': '1'},
  );
  final stdout = process.stdout.transform(utf8.decoder).join();
  final stderr = process.stderr
      .transform(const Utf8Decoder(allowMalformed: true))
      .join();
  process.stdin.add(utf8.encode(jsonEncode(request)));
  await process.stdin.close();
  final status = await process.exitCode;
  final error = (await stderr).trim();
  if (status != 0) {
    throw StateError(error.substring(max(0, error.length - 800)));
  }
  return jsonDecode(await stdout);
}

/// Recheck identity after the asynchronous scan. An undo can replace a
/// line even if the new recording has the same path.
bool applyReport(Script script, List<Take> scanned, List<Json> rows) {
  if (rows.length != scanned.length) return false;
  for (final (i, row) in rows.indexed) {
    if (reviewLine(script, row)?.take != scanned[i]) return false;
  }
  for (final row in rows) {
    final line = reviewLine(script, row)!;
    final meta = line.take!.meta;
    meta['review'] = row['issues'];
    meta['heard'] = row['heard'];
    meta['similarity'] = row['similarity'];
    meta['report'] = {
      for (final key in ['seconds', 'db', 'speed', 'span', 'f0', 'findings'])
        if (row[key] != null) key: row[key],
    };
    if (!line.locked &&
        !line.stale &&
        line.cuts.isEmpty &&
        row.containsKey('alignment')) {
      meta['alignment'] = row['alignment'];
    }
  }
  return true;
}

Line? reviewLine(Script? script, Json row) {
  final n = row['number'];
  if (script == null || n is! int || n <= 0 || n > script.lines.length) {
    return null;
  }
  final line = script.lines[n - 1];
  return line.take?.path == row['path'] ? line : null;
}

List<Json> reviewRows(Script? script) {
  final rows = <Json>[];
  if (script == null) return rows;
  for (final (i, line) in script.lines.indexed) {
    final take = line.take;
    if (take == null) continue;
    final meta = take.meta;
    if (!meta.containsKey('review') &&
        meta['accelerating'] != true &&
        meta['warning'] == null &&
        meta['bad'] == null &&
        !meta.containsKey('alignment')) {
      continue;
    }
    final plan = jsonObject(meta['alignment']);
    final report = jsonObject(meta['report']);
    final issues = [...jsonList(meta['review'])];
    final extra = [
      if (meta['accelerating'] == true && !issues.contains('accelerating'))
        'accelerating',
      if (meta['warning'] != null) meta['warning'].toString(),
    ];
    rows.add({
      'seconds': take.duration,
      ...report,
      if (report['findings'] is List)
        'findings': [
          ...jsonList(report['findings']),
          for (final kind in extra) {'kind': kind},
        ],
      'path': take.path,
      'number': i + 1,
      'text': take.text,
      'role': meta['role'] ?? line.role,
      'style': meta['style'],
      'ignored': line.ignored,
      'bad': meta['bad'],
      'issues': [...issues, ...extra],
      'heard': meta['heard'],
      'similarity': meta['similarity'],
      if (!line.stale &&
          plan.isNotEmpty &&
          jsonEncode(plan['captions']) == jsonEncode(line.captions))
        'alignment': plan,
    });
  }
  return rows;
}

bool suspect(Json row) =>
    row['ignored'] != true &&
    (row['bad'] == true ||
        (row['bad'] != false && jsonList(row['issues']).isNotEmpty));

void selectSuspects(Script script, Iterable<Json> rows) {
  final selected = {
    for (final row in rows.where(suspect)) reviewLine(script, row),
  };
  for (final line in script.lines) {
    line.selected = !line.locked && selected.contains(line);
  }
}

ReviewClip reviewClip(Json row, [Json? finding]) {
  final path = row['path'] as String;
  final start = finding?['start'] as num?;
  final end = finding?['end'] as num? ?? start;
  final seconds = row['seconds'] as num;
  return (
    path: path,
    label: [
      if (row['number'] != null) '#${row["number"]}' else p.basename(path),
      if (finding != null) reason(finding),
    ].join(' · '),
    start: start == null
        ? null
        : Duration(milliseconds: max(0, (start * 1000).round() - 850)),
    end: end == null
        ? null
        : Duration(milliseconds: (min(seconds, end + 1.4) * 1000).ceil()),
  );
}

List<Json> findings(Json row) {
  if (row['findings'] is List) {
    return jsonList(row['findings']).map(jsonObject).toList();
  }
  return [
    for (final item in jsonList(row['issues']).whereType<String>())
      {
        'kind': item,
        if (RegExp(r'^(?:≈|silence |clip |tail )([0-9.]+)').firstMatch(item)
            case final match?)
          'start': double.tryParse(match[1]!),
      },
  ];
}

/// What a message an engine left with its audio asks for; its own words are
/// in the history details.
String engineNote(String message) => message.contains('length limit')
    ? t.production.cutOff
    : t.history.warningShort;

String reason(Json finding) {
  final l = t.production;
  final kind = finding['kind'];
  final name = switch (kind) {
    'silence' => l.silence,
    'clip' => l.clip,
    'tail' => l.tail,
    'noise?' => l.noise,
    'breath?' => l.breath,
    'music / tonal bed?' => l.music,
    'short/silent' => l.short,
    'reverb?' => l.reverb,
    'duplicate' => l.same,
    'omission' => l.omission,
    'repeat' => l.repeat,
    'extra' => l.extra,
    'substitution' => l.substitution,
    'consecutive ASR mismatches' => l.asrRun,
    'accelerating' => l.faster,
    'voice drift?' => l.drift,
    'speaker?' => l.different,
    'level' => l.level,
    'tempo' => l.tempo,
    'pitch' => l.register,
    'shout?' => l.loud,
    'narrow pitch range' => l.narrow,
    _ => engineNote('$kind'),
  };
  final detail = finding['detail'];
  if (detail == null) return name;
  // Values that differ from the rest of the group come as "take / median".
  final measured = RegExp(r'^(-?[\d.]+) / (-?[\d.]+) (.+)$')
      .firstMatch('$detail');
  if (measured != null) {
    return l.versusGroup(
      name: name,
      value: measured[1]!,
      median: measured[2]!,
      unit: measured[3]!,
    );
  }
  final (:said, :wrong) = _reading('$detail');
  return switch (kind) {
    'omission' when said != null => '$name$_colon$said',
    'extra' || 'repeat' when wrong != null => '$name$_colon$wrong',
    _ => '$name$_colon$detail',
  };
}

String get _colon => t.common.colon;

/// The two sides of "expected → heard"; an empty one is written as ∅.
({String? said, String? wrong}) _reading(String detail) {
  final parts = detail.split(' → ');
  if (parts.length != 2) return (said: null, wrong: null);
  String? side(String text) => text == '∅' ? null : text;
  return (said: side(parts[0]), wrong: side(parts[1]));
}
