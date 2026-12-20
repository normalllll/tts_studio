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
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/src/rust/api/assets.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/synthesis/logic.dart';

/// One worker process per batch, so large optional models are unloaded before
/// switching from analysis to Studio inference or training.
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

class Lab extends ConsumerStatefulWidget {
  const Lab({required this.script, required this.onReview, super.key});
  final Script? script;
  final VoidCallback onReview;
  @override
  ConsumerState<Lab> createState() => _LabState();
}

class _LabState extends ConsumerState<Lab> {
  final fields = <String, String>{
    'name': 'speaker',
    'epochs': '1',
    'lr': '0.000002',
    'language': 'Auto',
    'goal': '0',
    'texts': '今日はいい天気ですね。\n这两段声音，你能听出区别吗？\nToday we are testing a longer passage with numbers, names and pauses.',
  };
  List<Json> rows = [];
  bool busy = false, speaker = false, onlyFlags = false;
  String goal = 'full', status = '';
  int page = 0;
  String value(String key) => fields[key]?.trim() ?? '';
  String get uid => DateTime.now().microsecondsSinceEpoch.toString();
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
      busy = true;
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
          busy = false;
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

  Future<Object?> call(String action, Json args) => runLab(value('python'), {
    'action': action,
    'root': value('root'),
    ...args,
  });
  @override
  void didUpdateWidget(Lab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.script != oldWidget.script &&
        rows.any((r) => r['number'] != null)) {
      rows = [];
      page = 0;
      status = '';
    }
  }

  void annotate(Json row, bool bad) {
    setState(() {
      row['bad'] = row['bad'] == bad ? null : bad;
      row['selected'] =
          row['bad'] == false ||
          (row['bad'] == null && jsonList(row['issues']).isEmpty);
    });
    final script = widget.script;
    if (script == null || row['number'] == null) return;
    for (final line in script.lines) {
      if (line.take?.path != row['path']) continue;
      line.take!.meta['bad'] = row['bad'];
      line.ignored = false;
      widget.onReview();
      break;
    }
  }

  Future<void> analyze(bool project) async {
    final list = <Json>[];
    final script = widget.script;
    if (project) {
      for (final (i, line) in script!.lines.indexed) {
        final take = line.take;
        if (take != null) {
          list.add({
            'path': take.path,
            'number': i + 1,
            'bad': take.meta['bad'],
            if (!line.stale &&
                !line.locked &&
                line.cuts.isEmpty &&
                line.captions.length > 1)
              'captions': [...line.captions],
            'text': take.text,
            'role': line.role,
            'language': take.meta['language'] ?? line.params['language'],
            'style': line.params['reference'],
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
    final result = await call('analyze', {
      'rows': list,
      'asr': value('asr'),
      'speaker': speaker,
      'aliases': aliases.isEmpty ? {} : jsonDecode(aliases),
    });
    if (!mounted || (project && script != widget.script)) return;
    rows = jsonList(result).map(jsonObject).toList();
    page = 0;
    onlyFlags = false;
    final byPath = {
      if (project)
        for (final line in script!.lines)
          if (line.take != null) line.take!.path: line,
    };
    for (final row in rows) {
      row['selected'] =
          row['bad'] == false ||
          (row['bad'] == null && jsonList(row['issues']).isEmpty);
      final line = byPath[row['path']];
      if (line == null) continue;
      final meta = line.take!.meta;
      meta['review'] = row['issues'];
      meta['heard'] = row['heard'];
      meta['similarity'] = row['similarity'];
      if (!line.locked && line.cuts.isEmpty && row.containsKey('alignment')) {
        meta['alignment'] = row['alignment'];
      }
    }
    if (project && script == widget.script && mounted) {
      widget.onReview();
      if (value('asr').isNotEmpty) {
        final eligible = script!.lines.where((line) => line.canAlign).length;
        status = '${t.production.readyCuts} · $eligible';
      }
    }
  }

  Future<void> listenAt(Json row, String time) async {
    final start = max(0.0, double.parse(time) - .75);
    final folder = await Directory.systemTemp.createTemp('studio-review-');
    final path = p.join(folder.path, 'preview.wav');
    await wave(
      path,
      await pcm(row['path'] as String, start: start, duration: 3),
    );
    if (mounted) await ref.read(playbackProvider.notifier).play(path);
  }

  void select() {
    final target = double.parse(value('goal'));
    var seconds = 0.0;
    for (final row in rows) {
      final duration = (row['seconds'] as num).toDouble();
      row['selected'] =
          (goal == 'full' || row['cluster'] == goal) &&
          (row['bad'] == false ||
              (row['bad'] == null && jsonList(row['issues']).isEmpty)) &&
          (target == 0 || seconds + duration <= target);
      if (row['selected'] == true) seconds += duration;
    }
  }

  Future<void> export(String action) async {
    final dir = await directory(switch (action) {
      'train' => t.production.train,
      'dataset' => t.production.dataset,
      _ => t.production.store,
    });
    if (dir == null) return;
    final out = p.join(dir, '$action-$uid');
    final info = await call(action, {
      'out': out,
      'name': value('name'),
      'epochs': value('epochs'),
      'lr': value('lr'),
      'language': value('language'),
      'resume': value('resume'),
      'data': value('data'),
      'checkpoint': value('checkpoint'),
      'texts': value('texts').split('\n'),
      if (action == 'dataset') 'rows': rows,
      if (value('aliases').isNotEmpty) 'aliases': jsonDecode(value('aliases')),
    });
    if (action == 'dataset') fields['data'] = out;
    if (action == 'package') {
      final entry = await ref
          .read(assetLibraryContentProvider.notifier)
          .importAsset(
            AssetImport(
              kind: 'qwen3_voice',
              source: out,
              name: value('name'),
              text: '',
              language: '',
              model: '',
            ),
          );
      status = entry.directory;
    } else {
      status = '$out · ${jsonEncode(info)}';
    }
  }

  Future<void> audition() async {
    final checkpoint = value('checkpoint');
    final parent = await directory(t.production.audition);
    if (parent == null) return;
    final voice = p.join(parent, 'evaluation-$uid');
    final name = '${value("name")} · ${p.basename(checkpoint)}';
    await call('package', {
      'out': voice,
      'checkpoint': checkpoint,
      'name': name,
    });
    for (final text in value(
      'texts',
    ).split('\n').where((s) => s.trim().isNotEmpty)) {
      if (!mounted) return;
      final outcome = await core.synthesize(
        requestId: 'eval-$uid',
        engineId: 'qwen3tts',
        text: text,
        paramsJson: jsonEncode({
          'voice': voice,
          'seed': 1234,
          'temperature': .9,
        }),
      );
      final entry = outcome.entry;
      if (entry != null && mounted) {
        ref.read(historyProvider.notifier).add(entry);
      }
    }
    status = '${t.app.history} · $checkpoint';
  }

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
    final shown = rows
        .where(
          (r) =>
              !onlyFlags ||
              r['bad'] == true ||
              jsonList(r['issues']).isNotEmpty ||
              (r.containsKey('alignment') &&
                  jsonObject(r['alignment'])['safe'] != true),
        )
        .toList();
    final selection = rows.where((r) => r['selected'] == true);
    final seconds = selection.fold<double>(
      0,
      (s, r) => s + (r['seconds'] as num),
    );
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
          path('root', l.root),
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
            ],
          ),
          if (status.isNotEmpty) FrostText(status, content: true),
          if (rows.isNotEmpty) ...[
            FrostWrap(
              children: [
                for (final s in {
                  'full': l.full,
                  'narration': l.narration,
                  'dialogue': l.dialogue,
                  'expressive': l.expressive,
                }.entries)
                  FrostTag(
                    label: s.value,
                    selected: goal == s.key,
                    onPressed: () => setState(() => goal = s.key),
                  ),
                SizedBox(width: 160, child: field('goal', l.goal)),
                button(l.pick, () async => select()),
                FrostTag(
                  label: l.review,
                  selected: onlyFlags,
                  onPressed: () => setState(() {
                    page = 0;
                    onlyFlags = !onlyFlags;
                  }),
                ),
              ],
            ),
            FrostText(
              '${selection.length} / ${rows.length} · ${seconds.toStringAsFixed(1)} s · ${l.annotation} ${labels.length} · FP $fp / FN $fn',
            ),
            for (final r in shown.skip(page * 8).take(8))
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
                        FrostTag(
                          label: p.basename(r['path'] as String),
                          selected: r['selected'] == true,
                          onPressed: () => setState(
                            () => r['selected'] = r['selected'] != true,
                          ),
                        ),
                        FrostText(
                          '${r["cluster"]} · ${r["f0"]} Hz · ${r["similarity"] ?? "–"} · ${jsonList(r["issues"]).join(" / ")}',
                        ),
                        for (final match in RegExp(
                          r'≈([0-9.]+)s',
                        ).allMatches(jsonList(r['issues']).join(' ')))
                          button(match[0]!, () => listenAt(r, match[1]!)),
                        for (final bad in [false, true])
                          FrostTag(
                            label: bad ? l.bad : l.ok,
                            selected: r['bad'] == bad,
                            onPressed: busy ? null : () => annotate(r, bad),
                          ),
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
                            button('▶ $point s', () => listenAt(r, '$point')),
                        ],
                      ),
                    SyncedTextField(
                      key: ValueKey(r['path']),
                      label: l.reviewText,
                      value: r['text'] as String,
                      onChanged: (v) => r['text'] = v,
                    ),
                  ],
                ),
              ),
            FrostWrap(
              children: [
                if (page > 0)
                  button(l.previous, () async {
                    page--;
                  }),
                if (shown.length > (page + 1) * 8)
                  button(l.next, () async {
                    page++;
                  }),
                button(
                  l.dataset,
                  selection.length < 2 ? null : () => export('dataset'),
                ),
              ],
            ),
          ],
          FrostDisclosure(
            title: l.trainTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FrostText(
                  l.trainingHint,
                  role: FrostTextRole.footnote,
                  tone: FrostTextTone.caution,
                ),
                field('name', l.speakerName),
                field('language', t.library.language),
                field('texts', l.evaluation, count: 5),
                path('data', l.chooseData),
                path('resume', l.resume),
                FrostWrap(
                  children: [
                    SizedBox(width: 140, child: field('epochs', l.epochs)),
                    SizedBox(width: 160, child: field('lr', 'LR')),
                    button(l.train, () => export('train')),
                  ],
                ),
                path('checkpoint', l.checkpoint),
                FrostWrap(
                  children: [
                    button(l.audition, audition),
                    button(l.store, () => export('package')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
