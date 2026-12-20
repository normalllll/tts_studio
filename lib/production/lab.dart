import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// One worker process per batch, so large optional models are unloaded before
/// switching from analysis to Studio inference.
Future<Object?> runLab(String python, Json request) async {
  if (!File(python).existsSync()) {
    throw FormatException(t.production.workerFailed);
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
      if (line.cuts.isEmpty &&
          !line.stale &&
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
    _ => kind.toString(),
  };
  return [name, if (finding['detail'] != null) finding['detail']].join(' · ');
}

class Lab extends ConsumerStatefulWidget {
  const Lab({
    required this.script,
    required this.onReview,
    required this.onSelect,
    required this.disabled,
    super.key,
  });
  final bool disabled;
  final VoidCallback onSelect;
  final Script? script;
  final VoidCallback onReview;
  @override
  ConsumerState<Lab> createState() => _LabState();
}

class _LabState extends ConsumerState<Lab> {
  final fields = <String, String>{};
  List<Json>? folderRows;
  bool running = false;
  bool get busy => running || widget.disabled;
  bool speaker = false, onlyFlags = false;
  String status = '';
  int page = 0;
  String value(String key) => fields[key]?.trim() ?? '';
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() {
        for (final k in ['python', 'root', 'asr']) {
          final saved = prefs.getString('studio.lab.$k');
          if (saved != null) fields.putIfAbsent(k, () => saved);
        }
      });
    });
  }

  Future<void> task(Future<void> Function() run) async {
    if (busy) return;
    setState(() {
      running = true;
      status = t.frost.loading;
    });
    try {
      await run();
    } catch (e) {
      status = errorText(e);
      FrostToast.error(status);
    } finally {
      if (mounted) {
        setState(() {
          running = false;
          if (status == t.frost.loading) status = '';
        });
      }
    }
  }

  Future<String?> directory(String title) async =>
      (await FilePicker.pickDirectory(dialogTitle: title))?.toFilePath();
  Future<void> pick(String key, String title) async {
    final path = key == 'python'
        ? (await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: ['exe'],
          ))?.path
        : await directory(title);
    if (path == null || !mounted) return;
    setState(() => fields[key] = path);
    if (['python', 'root', 'asr'].contains(key)) {
      await (await SharedPreferences.getInstance()).setString(
        'studio.lab.$key',
        path,
      );
    }
  }

  @override
  void didUpdateWidget(Lab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.script != oldWidget.script) {
      folderRows = null;
      page = 0;
      status = '';
    }
  }

  void annotate(Json row, bool bad) {
    final line = reviewLine(widget.script, row);
    final value = row['bad'] == bad ? null : bad;
    if (line != null) {
      line.take!.meta['bad'] = value;
      line.ignored = false;
      widget.onReview();
    } else if (row['number'] == null) {
      setState(() => row['bad'] = value);
    }
  }

  Future<void> analyze(bool project) async {
    final list = <Json>[];
    final script = widget.script;
    final scanned = <Take>[];
    if (project) {
      for (final (i, line) in script!.lines.indexed) {
        final take = line.take;
        if (take != null) {
          scanned.add(take);
          list.add({
            'path': take.path,
            'number': i + 1,
            'continued': script.linked(i),
            'bad': take.meta['bad'],
            if (!line.stale &&
                !line.locked &&
                line.cuts.isEmpty &&
                line.captions.length > 1)
              'captions': [...line.captions],
            'text': take.text,
            'role': take.meta['role'] ?? line.role,
            'language': take.meta['language'] ?? take.params['language'],
            'style': jsonEncode([
              take.meta['engine'] ?? line.engine,
              take.meta['style'],
              take.params['voice'],
              take.params['reference'],
            ]),
          });
        }
      }
    } else {
      final folder = await directory(t.production.scan);
      if (folder == null) return;
      await for (final file in Directory(folder).list(followLinks: false)) {
        if (file is! File || p.extension(file.path).toLowerCase() != '.wav') {
          continue;
        }
        final txt = File(p.setExtension(file.path, '.txt'));
        list.add({
          'path': file.path,
          'text': await txt.exists() ? await txt.readAsString() : '',
        });
      }
    }
    if (list.isEmpty) throw StateError(t.frost.noItems);
    if (!project) {
      list.sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
    }
    final aliases = value('aliases');
    final result = await runLab(value('python'), {
      'action': 'analyze',
      'root': value('root'),
      'rows': list,
      'asr': value('asr'),
      'speaker': speaker,
      'aliases': aliases.isEmpty ? {} : jsonDecode(aliases),
    });
    if (!mounted || script != widget.script) return;
    final rows = jsonList(result).map(jsonObject).toList();
    if (project && !applyReport(script!, scanned, rows)) {
      status = t.production.changedTakes;
      return;
    }
    folderRows = project ? null : rows;
    page = 0;
    onlyFlags = false;
    if (project) {
      widget.onReview();
      if (value('asr').isNotEmpty) {
        final eligible = script!.lines.where((line) => line.canAlign).length;
        status = '${t.production.readyCuts} · $eligible';
      }
    }
  }

  Future<void> listen(List<ReviewClip> queue) =>
      ref.read(playbackProvider.notifier).review(queue);

  Widget button(String title, Future<void> Function()? run) =>
      FrostButton.plain(
        label: title,
        onPressed: busy || run == null ? null : () => task(run),
      );
  Widget path(String key, String label) => Row(
    children: [
      Expanded(
        child: SyncedTextField(
          value: value(key),
          enabled: !busy,
          label: label,
          onChanged: (v) => fields[key] = v,
        ),
      ),
      FrostButton.icon(
        icon: FrostIconSet.of(context).folder,
        label: label,
        onPressed: busy ? null : () => pick(key, label),
      ),
    ],
  );
  Widget field(String key, String label, {int count = 1}) => SyncedTextField(
    value: value(key),
    label: label,
    enabled: !busy,
    maxLines: count,
    onChanged: (v) => fields[key] = v,
  );

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final rows = folderRows ?? reviewRows(widget.script);
    final shown = rows
        .where(
          (r) =>
              !onlyFlags ||
              suspect(r) ||
              (r['ignored'] != true &&
                  r['bad'] == null &&
                  r.containsKey('alignment') &&
                  jsonObject(r['alignment'])['safe'] != true),
        )
        .toList();
    final current = min(page, max(0, (shown.length - 1) ~/ 8));
    final seconds = shown.fold<double>(0, (s, r) => s + (r['seconds'] as num));
    final labels = rows.where((r) => r['bad'] != null);
    final fp = labels
        .where((r) => r['bad'] == false && jsonList(r['issues']).isNotEmpty)
        .length;
    final fn = labels
        .where((r) => r['bad'] == true && jsonList(r['issues']).isEmpty)
        .length;
    return FrostDisclosure(
      title: l.laboratory,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          path('python', l.python),
          if (speaker) path('root', l.root),
          path('asr', l.whisper),
          field('aliases', l.aliases),
          FrostText(l.libraryHint, role: FrostTextRole.footnote),
          if (widget.script != null)
            FrostText(l.alignHint, role: FrostTextRole.footnote),
          FrostWrap(
            children: [
              FrostTag(
                label: l.speaker,
                selected: speaker,
                onPressed: busy
                    ? null
                    : () => setState(() => speaker = !speaker),
              ),
              button(
                l.analyze,
                widget.script == null ? null : () => analyze(true),
              ),
              button(l.scan, () => analyze(false)),
              if (folderRows != null && widget.script != null)
                button(l.report, () async {
                  folderRows = null;
                  page = 0;
                  onlyFlags = false;
                }),
            ],
          ),
          if (status.isNotEmpty) FrostText(status, content: true),
          if (rows.isNotEmpty) ...[
            FrostText(l.reviewHint, role: FrostTextRole.footnote),
            FrostWrap(
              children: [
                FrostTag(
                  label: l.review,
                  selected: onlyFlags,
                  onPressed: () => setState(() {
                    page = 0;
                    onlyFlags = !onlyFlags;
                  }),
                ),
                if (shown.isNotEmpty)
                  button(
                    l.playBatch,
                    () => listen([for (final r in shown) reviewClip(r)]),
                  ),
                if (folderRows == null &&
                    widget.script != null &&
                    shown.any(
                      (r) =>
                          suspect(r) &&
                          reviewLine(widget.script, r)?.locked == false,
                    ))
                  button(l.redoFlags, () async {
                    selectSuspects(widget.script!, shown);
                    widget.onSelect();
                  }),
                Consumer(
                  builder: (context, ref, _) {
                    final label = ref.watch(
                      playbackProvider.select((s) => s.review),
                    );
                    return label == null
                        ? const SizedBox.shrink()
                        : FrostButton.plain(
                            label: '${l.stopBatch} · $label',
                            onPressed: () =>
                                ref.read(playbackProvider.notifier).stop(),
                          );
                  },
                ),
              ],
            ),
            FrostText(
              '${shown.length} / ${rows.length} · ${seconds.toStringAsFixed(1)} s · ${l.annotation} ${labels.length} · ${l.errors} $fp / $fn',
            ),
            for (final r in shown.skip(current * 8).take(8))
              Padding(
                padding: const EdgeInsets.only(top: FrostGap.related),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FrostWrap(
                      children: [
                        if (r['number'] != null)
                          FrostBadge(label: '#${r["number"]}'),
                        AudioPreviewButton(path: r['path'] as String),
                        FrostText(
                          [
                            if (r['role'] != null) r['role'],
                            if (r['style'] != null) r['style'],
                            p.basename(r['path'] as String),
                          ].join(' · '),
                        ),
                        FrostText(
                          [
                            if (r['f0'] != null) '${r["f0"]} Hz',
                            if (r['similarity'] != null)
                              '${l.similarity} ${r["similarity"]}',
                          ].join(' · '),
                        ),
                        if (reviewLine(widget.script, r) case final line?) ...[
                          FrostTag(
                            label: l.ignore,
                            selected: line.ignored,
                            onPressed: busy
                                ? null
                                : () {
                                    line.ignored = !line.ignored;
                                    widget.onReview();
                                  },
                          ),
                          if (!line.locked)
                            FrostTag(
                              label: l.redoOne,
                              selected: line.selected,
                              onPressed: busy
                                  ? null
                                  : () {
                                      line.selected = !line.selected;
                                      widget.onSelect();
                                    },
                            ),
                        ],
                        for (final bad in [false, true])
                          FrostTag(
                            label: bad ? l.bad : l.ok,
                            selected: r['bad'] == bad,
                            onPressed: busy ? null : () => annotate(r, bad),
                          ),
                      ],
                    ),
                    for (final f in findings(r))
                      Row(
                        children: [
                          button(
                            f['start'] == null
                                ? '▶ ${l.whole}'
                                : '▶ ${f["start"]} s',
                            () => listen([reviewClip(r, f)]),
                          ),
                          const SizedBox(width: FrostGap.related),
                          Expanded(child: FrostText(reason(f), content: true)),
                        ],
                      ),
                    if (r['heard'] != null) FrostText('ASR · ${r["heard"]}'),
                    if (r.containsKey('alignment'))
                      FrostWrap(
                        children: [
                          FrostText(
                            jsonObject(r['alignment'])['safe'] == true
                                ? l.readyCuts
                                : l.verifyCuts,
                            role: FrostTextRole.footnote,
                          ),
                          for (final point in jsonList(
                            jsonObject(r['alignment'])['cuts'],
                          ))
                            button(
                              '▶ $point s',
                              () => listen([
                                reviewClip(r, {'start': point}),
                              ]),
                            ),
                        ],
                      ),
                    if ((r['text'] as String).isNotEmpty)
                      FrostText(
                        '${l.reviewText} · ${r["text"]}',
                        content: true,
                      ),
                  ],
                ),
              ),
            FrostWrap(
              children: [
                if (current > 0)
                  button(l.previous, () async {
                    page = current - 1;
                  }),
                if (shown.length > (current + 1) * 8)
                  button(l.next, () async {
                    page = current + 1;
                  }),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
