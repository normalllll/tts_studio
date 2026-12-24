import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/explorer.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/params/param_form.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/styles.dart';

class ProductionPage extends ConsumerStatefulWidget {
  const ProductionPage({super.key});
  @override
  ConsumerState<ProductionPage> createState() => _ProductionState();
}

class _ProductionState extends ConsumerState<ProductionPage> {
  final input = TextEditingController();
  final actor = TextEditingController();
  final undo = <String>[];
  Script? project;
  bool group = true,
      keepLines = true,
      busy = false,
      cancelled = false,
      reviewOnly = false;
  bool showPreview = false, roleLabels = false;
  bool paused = false;
  int previewPage = 0;
  bool batchVoices = false;
  String mode = 'off';
  int limit = 100;
  String? request;
  String progress = '';
  static const _key = 'production.last';
  List<Line> get lines => project?.lines ?? [];
  Iterable<Line> get selection => lines.where((l) => l.selected && !l.locked);
  String get uid => DateTime.now().microsecondsSinceEpoch.toString();
  @override
  void dispose() {
    input.dispose();
    actor.dispose();
    super.dispose();
  }

  Future<void> guard(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      cancelled = false;
      paused = false;
    });
    try {
      await action();
    } catch (e) {
      FrostToast.error(errorText(e));
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          request = null;
          progress = '';
        });
      }
    }
  }

  void change(VoidCallback action) {
    if (busy || project == null) return;
    remember();
    setState(action);
    save();
  }

  void remember([String? snapshot]) {
    undo.add(snapshot ?? jsonEncode(lines));
    if (undo.length > 30) undo.removeAt(0);
  }

  void save() {
    try {
      project!.save();
    } catch (e) {
      FrostToast.error(errorText(e));
    }
  }

  void revert() {
    final restored = jsonList(jsonDecode(undo.removeLast()))
        .map((v) => Line.read(project!.folder, jsonObject(v)))
        .toList();
    setState(() {
      lines
        ..clear()
        ..addAll(restored);
    });
    save();
  }

  Future<void> use(Script s) async {
    if (!mounted) return;
    setState(() {
      project = s;
      mode = s.continuation;
      undo.clear();
      reviewOnly = false;
      batchVoices = false;
    });
    await (await SharedPreferences.getInstance()).setString(_key, s.file.path);
  }

  Future<void> open({bool last = false}) async {
    final path = last
        ? (await SharedPreferences.getInstance()).getString(_key)
        : (await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: ['json'],
            dialogTitle: t.production.open,
          ))?.path;
    if (path == null) {
      if (last) FrostToast.warning(t.frost.noItems);
      return;
    }
    await use(Script.open(File(path)));
  }

  ({String id, String name, Json params}) draft() {
    final d = ref.read(draftProvider);
    final id = d.engineId;
    if (id == null) throw UserMessage(t.synthesis.engineNotReady);
    final desc = ref.read(engineDescriptionProvider(id));
    final values = d.paramsFor(id);
    if (id == 'qwen3tts' &&
        values['semantic_reference'] == true &&
        desc != null &&
        !desc.params.any((s) => s.key == 'semantic_reference')) {
      throw UserMessage(t.params.unsupportedReference);
    }
    final params = desc == null
        ? engineValues(values)
        : requestParams(desc.params, values);
    final name = actor.text.trim();
    final role = roleOf(values);
    return (
      id: id,
      name: name.isNotEmpty
          ? name
          : role.isNotEmpty
          ? role
          : id,
      params: {
        ...params,
        if (values['_mix'] != null) '_mix': values['_mix'],
        if (values['_style'] != null) '_style': values['_style'],
      },
    );
  }

  int? engineMaximum(String id) =>
      ref.read(engineDescriptionProvider(id))?.maxTextChars;

  int budget(Line line) => line.limit(maximum: engineMaximum(line.engine));

  List<ScriptUnit> preview(String source) {
    final d = ref.read(draftProvider);
    final id = d.engineId;
    final cap = id == null
        ? limit
        : requestLimit(id, d.paramsFor(id), maximum: engineMaximum(id));
    return parseScript(
      source,
      limit: min(limit, cap),
      group: group,
      preserveLines: keepLines,
      labels: roleLabels,
    );
  }

  Future<void> importScript() async {
    final path = (await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['txt'],
    ))?.path;
    if (path == null) return;
    final raw = await File(path).readAsString();
    if (!mounted) return;
    if (raw.trim().isEmpty) throw UserMessage(t.synthesis.enterText);
    input.text = input.text.isEmpty ? raw : '${input.text}\n$raw';
    setState(() {
      previewPage = 0;
      showPreview = true;
    });
  }

  Future<void> append({bool fresh = false}) async {
    final raw = input.text.isEmpty ? ref.read(draftProvider).text : input.text;
    if (raw.trim().isEmpty) throw UserMessage(t.synthesis.enterText);
    final style = draft();
    final parts = preview(raw);
    final extending = !fresh && project != null;
    if (fresh || project == null) {
      final dir = await FilePicker.pickDirectory(
        dialogTitle: t.production.newProject,
      );
      if (dir == null) return;
      await use(
        Script(Directory(p.join(dir.toFilePath(), 'Studio-$uid')))
          ..continuation = mode,
      );
    }
    if (extending) remember();
    for (final l in lines) {
      l.selected = false;
    }
    lines.addAll(
      parts.map(
        (part) =>
            Line(
                part.captions,
                style.id,
                part.role ?? style.name,
                engineValues(style.params),
                effects: jsonObject(style.params['_mix']),
              )
              ..style = style.params['_style'] as String?
              ..namedRole = part.role != null,
      ),
    );
    showPreview = false;
    previewPage = 0;
    input.clear();
    save();
  }

  Future<void> generate(
    List<Line> jobs, {
    Json? assisted,
    bool independent = false,
  }) async {
    assert(assisted == null || jobs.length == 1);
    if (jobs.isEmpty) return;
    remember();
    final queue = project!.queue(jobs, byVoice: batchVoices);
    final persistent = assisted == null && !independent;
    if (persistent) {
      for (final line in queue) {
        line.pending = true;
      }
      project!.save();
    }
    for (final (i, line) in queue.indexed) {
      if (paused || cancelled || !mounted) break;
      if (line.locked) continue;
      final id = 'studio-$uid';
      setState(() {
        request = id;
        progress = '${i + 1} / ${jobs.length}  ·  #${lines.indexOf(line) + 1}';
      });
      try {
        final index = lines.indexOf(line);
        final maxChars = budget(line);
        if (line.text.runes.length > maxChars) {
          throw UserMessage(
            '#${index + 1} · ${t.production.overLimit} ($maxChars)',
          );
        }
        final prior = await project!.contextFor(
          index,
          independent: independent,
        );
        if (cancelled || !mounted) break;
        final outcome = await core.synthesize(
          requestId: id,
          engineId: line.engine,
          text: line.text,
          paramsJson: jsonEncode(
            assisted ?? {...line.params, '_project_context': ?prior},
          ),
        );
        final entry = outcome.entry;
        if (entry == null) break;
        if (mounted) ref.read(historyProvider.notifier).add(entry);
        final path = p.join(project!.folder.path, '$id.wav');
        await File(entry.audioPath).copy(path);
        final original = File(p.setExtension(entry.audioPath, '.original.wav'));
        if (await original.exists()) {
          await original.copy(p.setExtension(path, '.original.wav'));
        }
        final meta = jsonObject(jsonDecode(entry.metadataJson));
        final params = jsonObject(jsonDecode(entry.paramsJson));
        await project!.record(
          index,
          Take(path, line.text, entry.durationSecs, params, {
            ...meta,
            if (assisted != null) 'standalone': {...line.params},
            'captions': [...line.captions],
            'engine': line.engine,
            'role': line.role,
            if (line.style != null) 'style': line.style,
          }),
        );
      } catch (e) {
        final raw = e is Problem ? e.detail : e.toString();
        final contextError =
            raw.contains('exceed model context') ||
            raw.contains('prompt exceeds') ||
            raw.contains('text exceeds the engine limit');
        line.failure = contextError
            ? '#${lines.indexOf(line) + 1} · ${t.production.contextFull}'
            : errorText(e);
      }
      line.pending = false;
      project!.save();
    }
    if (cancelled && persistent) {
      for (final line in queue) {
        line.pending = false;
      }
      project!.save();
    }
  }

  void cancel() {
    cancelled = true;
    if (request != null) core.cancelSynthesis(requestId: request!);
  }

  Future<void> split(int i, [int at = 1]) async {
    final line = lines[i];
    final take = line.take;
    final before = jsonEncode(lines);
    final previousCuts = line.cuts;
    final clips = take != null && !line.stale
        ? await splitAudio(line, project!.folder, at: at)
        : null;
    final rest = line.splitAt(at);
    lines.insert(i + 1, rest);
    line.choose(-1);
    if (clips != null) {
      for (final (part, recording) in [
        (line, clips.first),
        (rest, clips.last),
      ]) {
        part.takes.add(
          Take(recording.path, part.text, recording.seconds, take!.params, {
            ...({...take.meta}
              ..removeWhere(
                (key, _) =>
                    key.startsWith('context_') ||
                    const [
                      '_codec',
                      'binding',
                      'listenBefore',
                      'listenAfter',
                      'accelerating',
                    ].contains(key),
              )
              ..remove('alignment')
              ..remove('captionCuts')
              ..remove('review')
              ..remove('ignored')
              ..remove('report')
              ..remove('bad')
              ..remove('heard')
              ..remove('similarity')),
            'captions': [...part.captions],
          }),
        );
        part.choose(part.takes.length - 1);
        part.effects = {...part.effects}..remove('target');
      }
      line.effects = {
        ...line.effects,
        'pause': setting(line.effects, 'sentence'),
      };
    }
    if (clips != null && previousCuts.isNotEmpty) {
      line.setCuts(previousCuts.take(at - 1).toList());
      rest.setCuts([
        for (final t in previousCuts.skip(at)) t - clips.first.seconds,
      ]);
    }
    remember(before);
    save();
  }

  Future<void> mix(List<Line> batch, {bool export = false}) async {
    final dir = export
        ? (await FilePicker.pickDirectory(dialogTitle: t.production.export))
              ?.toFilePath()
        : (await Directory.systemTemp.createTemp('studio-preview-')).path;
    if (dir == null) return;
    final result = await exportMix(
      batch,
      Directory(p.join(dir, 'Studio-$uid')),
      parts: export,
      includesEnd: batch.last == lines.last,
    );
    if (!mounted) return;
    if (result.review.isNotEmpty) {
      FrostToast.warning('${t.production.review}: ${result.review.join(", ")}');
    }
    if (export) {
      await revealInExplorer(result.path);
    } else {
      await ref.read(playbackProvider.notifier).play(result.path);
    }
  }

  Future<void> edit(Line line) async {
    final text = TextEditingController(
      text: line.captions.map((s) => s.trim()).join('\n'),
    );
    final cuts = TextEditingController(text: line.cuts.join(', '));
    final fx = {...line.effects};
    final l = t.production;
    final duration = line.stale ? null : line.take?.duration;
    final desc = ref.read(engineDescriptionProvider(line.engine));
    final native = [
      for (final spec in desc?.params ?? const <ParamSpec>[])
        if (const {
              'duration_sec',
              'duration_scale',
              'speed',
              'pause',
              'pitch',
              'prosody',
            }.contains(spec.key) &&
            spec.isVisible(line.params))
          '${spec.title} · ${line.params[spec.key] ?? spec.defaultValue}',
    ];
    try {
      await showFrostFormDialog(
        context: context,
        title: l.edit,
        submitLabel: t.common.apply,
        sections: [
          FrostFormSection(
            children: [
              FrostTextField(
                controller: text,
                label: l.captions,
                minLines: 2,
                maxLines: 6,
                help: l.neighbors,
              ),
              if (native.isNotEmpty)
                FrostText(
                  '${l.nativeTiming} · ${native.join(" / ")}',
                  role: FrostTextRole.footnote,
                ),
              if (duration != null)
                FrostTextField(
                  controller: cuts,
                  label: l.cuts,
                  help: line.suggestedCuts.isEmpty
                      ? l.estimated
                      : '${l.cutHints} ${line.suggestedCuts.join(", ")} s',
                ),
              StatefulBuilder(
                builder: (context, update) {
                  Widget number(
                    String key,
                    String label,
                    double initial,
                    double min,
                    double max,
                    double step,
                  ) => SizedBox(
                    width: 176,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FrostText(label, role: FrostTextRole.footnote),
                        FrostNumberField(
                          value: setting(fx, key, initial),
                          min: min,
                          max: max,
                          step: step,
                          decimals: 2,
                          onChanged: (v) => update(() => fx[key] = v),
                        ),
                      ],
                    ),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FrostText(l.post, role: FrostTextRole.headline),
                      const SizedBox(height: FrostGap.related),
                      FrostWrap(
                        children: [
                          number('speed', l.speed, 1, .7, 1.4, .05),
                          number('pitch', l.pitch, 0, -6, 6, .5),
                          number('sentence', l.sentence, 0, 0, 3, .05),
                          if (line != lines.last)
                            number('pause', l.pause, .25, 0, 5, .05),
                          number('target', l.target, 0, 0, 600, .1),
                          FrostTag(
                            label: l.lockGaps,
                            selected: fx['lockGaps'] == true,
                            onPressed: () => update(
                              () => fx['lockGaps'] = fx['lockGaps'] != true,
                            ),
                          ),
                          FrostTag(
                            label: l.normalize,
                            selected: fx['normalize'] == true,
                            onPressed: () => update(
                              () => fx['normalize'] = fx['normalize'] != true,
                            ),
                          ),
                          FrostButton.plain(
                            label: t.common.restoreDefault,
                            onPressed: () => update(() => fx.clear()),
                          ),
                        ],
                      ),
                      if (duration != null)
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: text,
                          builder: (context, value, child) {
                            final parts = value.text
                                .split('\n')
                                .where((c) => c.trim().isNotEmpty)
                                .length;
                            if (parts == 0) {
                              return FrostText(t.synthesis.enterText);
                            }
                            try {
                              final plan = lineTiming(
                                duration,
                                fx,
                                parts,
                                last: line == lines.last,
                              );
                              return FrostText(
                                [
                                  '${l.sourceTime} ${duration.toStringAsFixed(3)} s',
                                  '${l.totalTime} ${plan.total.toStringAsFixed(3)} s',
                                  '${l.effectiveTempo} ${plan.speed.toStringAsFixed(3)}×',
                                  if (parts > 1)
                                    '${l.sentence} ${plan.sentence.toStringAsFixed(3)}',
                                  if (line != lines.last)
                                    '${l.pause} ${plan.pause.toStringAsFixed(3)}',
                                ].join('  ·  '),
                              );
                            } on RangeError {
                              return FrostText(
                                l.tooFar,
                                tone: FrostTextTone.caution,
                              );
                            }
                          },
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ],
        onSubmit: () {
          try {
            final captions = text.text
                .split('\n')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
            if (captions.isEmpty) throw UserMessage(t.synthesis.enterText);
            final changed =
                captions.join('\n') !=
                line.captions.map((s) => s.trim()).join('\n');
            final edited = changed
                ? [
                    for (final (i, s) in captions.indexed)
                      if (i > 0 && RegExp(r'[a-zA-Z0-9]').hasMatch(s[0]))
                        ' $s'
                      else
                        s,
                  ]
                : line.captions;
            final recordingMatches =
                line.take?.text == spoken(edited) && duration != null;
            final keepCuts = !changed || cuts.text != line.cuts.join(', ');
            final points =
                !recordingMatches || !keepCuts || cuts.text.trim().isEmpty
                ? <double>[]
                : cuts.text
                      .split(RegExp(r'[,，\s]+'))
                      .map(double.parse)
                      .toList();
            if (points.isNotEmpty &&
                (points.length != captions.length - 1 ||
                    duration == null ||
                    points.indexed.any(
                      (item) =>
                          !(item.$2 >
                                  (item.$1 == 0 ? 0 : points[item.$1 - 1]) &&
                              item.$2 < duration),
                    ))) {
              throw UserMessage(l.badRange);
            }
            if (recordingMatches) {
              lineTiming(
                duration,
                fx,
                captions.length,
                last: line == lines.last,
              );
            }
            change(() {
              if (changed) {
                final scene = line.sceneEnd;
                line.pending = false;
                line.captions = edited;
                if (scene) line.captions.last += '\n\n';
              }
              line.setCuts(points);
              line.effects = fx;
            });
            return true;
          } catch (e) {
            FrostToast.error(errorText(e));
            return false;
          }
        },
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        text.dispose();
        cuts.dispose();
      });
    }
  }

  Future<void> saveStyle(Line line) async {
    await openStyle(
      ref,
      line.engine,
      Preset(
        name: '',
        params: {
          ...line.params,
          '_role': line.role,
          '_mix': {...line.effects}..remove('target'),
          if (line.take != null) '_preview': line.take!.path,
        },
      ),
      create: true,
    );
  }

  Widget button(String label, VoidCallback? action) => FrostButton.plain(
    label: label,
    size: FrostControlSize.compact,
    onPressed: busy ? null : action,
  );
  Widget card(int i, List<int> offsets) {
    final line = lines[i], take = line.take, l = t.production;
    final duration = take == null
        ? ''
        : ' · ${take.duration.toStringAsFixed(2)} s';
    final warning =
        line.failure ??
        (line.stale
            ? l.stale
            : take?.meta['bad'] == true
            ? l.bad
            : take?.meta['warning']?.toString() ??
                  (take?.meta['bad'] != false &&
                          jsonList(take?.meta['review']).isNotEmpty
                      ? findings({
                              ...jsonObject(take?.meta['report']),
                              'issues': take?.meta['review'],
                            })
                            .where((f) => f['note'] != true)
                            .map(reason)
                            .join(' · ')
                      : l.estimated));
    final next = i + 1 < lines.length ? lines[i + 1] : null;
    final assisted = i == 0 || mode != 'off'
        ? null
        : line.assistedBy(lines[i - 1]);
    final seams = project!.seams(i);
    final used = take?.meta['context_used'];
    final cap = budget(line);
    final over = line.text.runes.length > cap;
    final unlocked = !line.locked;
    return SectionCard(
      title:
          '#${i + 1}  ·  ${line.role}  /  ${line.style ?? line.engine}$duration',
      footnote: line.needsReview && take?.meta['accelerating'] != true
          ? warning
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offsets.length > i + 1)
            FrostText(
              '${stamp(offsets[i])} → ${stamp(offsets[i + 1])}',
              role: FrostTextRole.footnote,
            )
          else if (offsets.length == i + 1 && take != null && !line.stale)
            FrostText(l.tooFar, tone: FrostTextTone.caution),
          FrostText(line.text, content: true),
          if (line.pending) FrostText(l.inQueue, role: FrostTextRole.footnote),
          if (over)
            FrostText(
              '${l.overLimit} · ${line.text.runes.length} / $cap',
              tone: FrostTextTone.caution,
            ),
          if (used != null)
            FrostText(
              [
                switch (used) {
                  'codes' => l.codesUsed,
                  'audio' => l.audioUsed,
                  'reset' => l.scopeReset,
                  _ => l.noPrior,
                },
                if (take?.meta['_codec'] == null) l.noCarry,
              ].join(' · '),
              role: FrostTextRole.footnote,
            ),
          if (!line.ignored && (seams.isNotEmpty || project!.brokenLink(i)))
            FrostText(
              [
                if (project!.brokenLink(i)) l.changedPrior,
                if (seams.isNotEmpty) '${l.checkSeam} ${seams.join("、")}',
              ].join(' · '),
            ),
          if (!line.ignored &&
              take?.meta['accelerating'] == true &&
              take?.meta['bad'] != false)
            FrostText(l.accelerating),
          if (line.captions.length > 1 &&
              (line.cuts.isNotEmpty || line.suggestedCuts.isNotEmpty))
            FrostText(
              line.cuts.isNotEmpty
                  ? '${l.activeCuts} ${line.cuts.join(", ")} s'
                  : '${l.cutHints} ${line.suggestedCuts.join(", ")} s · ${line.canAlign ? l.readyCuts : l.verifyCuts}',
              role: FrostTextRole.footnote,
            ),
          const SizedBox(height: FrostGap.related),
          FrostWrap(
            children: [
              FrostTag(
                label: line.selected ? l.selected : l.select,
                selected: line.selected,
                onPressed: busy
                    ? null
                    : () => setState(() => line.selected = !line.selected),
              ),
              FrostTag(
                label: line.locked ? l.locked : l.lock,
                selected: line.locked,
                onPressed: busy
                    ? null
                    : () => change(() {
                        line.locked = !line.locked;
                        if (line.locked) line.pending = false;
                      }),
              ),
              if (take != null) ...[
                AudioPreviewButton(path: take.path),
                if (File(p.setExtension(take.path, '.original.wav'))
                    .existsSync())
                  button(
                    t.production.original,
                    () => ref
                        .read(playbackProvider.notifier)
                        .toggle(p.setExtension(take.path, '.original.wav')),
                  ),
                button(l.listen, () => guard(() => mix([line]))),
                button(
                  l.context,
                  () => guard(
                    () => mix(
                      lines
                          .sublist(max(0, i - 1), min(lines.length, i + 2))
                          .where((e) => e.take != null)
                          .toList(),
                    ),
                  ),
                ),
              ],
              if (line.engine == 'qwen3tts' && i > 0)
                FrostTag(
                  label: l.sceneStart,
                  selected: line.sceneStart,
                  onPressed: busy || !unlocked
                      ? null
                      : () => change(() => line.sceneStart = !line.sceneStart),
                ),
              if (unlocked) ...[
                button(l.edit, () => edit(line)),
                if (line.canAlign)
                  button(l.acceptCuts, () => change(line.acceptAlignment)),
                button(
                  take == null ? t.synthesis.generate : l.redo,
                  () => guard(() => generate([line])),
                ),
                if (mode != 'off' &&
                    i > 0 &&
                    !line.sceneStart &&
                    line.engine == 'qwen3tts')
                  button(
                    l.independentOnce,
                    () => guard(() => generate([line], independent: true)),
                  ),
                if (assisted != null)
                  button(
                    l.assisted,
                    () => guard(() => generate([line], assisted: assisted)),
                  ),
                if (next != null)
                  FrostTag(
                    label: l.keepBoundary,
                    selected: line.boundaryAfter,
                    onPressed: busy
                        ? null
                        : () => change(
                            () => line.boundaryAfter = !line.boundaryAfter,
                          ),
                  ),
                if (next != null && line.compatible(next))
                  button(l.merge, () => change(() => project!.merge(i))),
                if (over ||
                    line.text.runes.length > limit ||
                    line.failure != null)
                  button(
                    l.reflow,
                    () => change(() => project!.reflow(i, min(limit, cap))),
                  ),
                if (line.captions.length == 2)
                  button(l.split, () => guard(() => split(i))),
                if (line.captions.length > 2)
                  FrostMenuAnchor(
                    entries: [
                      for (var j = 1; j < line.captions.length; j++)
                        FrostMenuAction(
                          '${l.splitAfter} $j · ${line.captions[j - 1].trim().characters.take(24)}',
                          onSelected: () => guard(() => split(i, j)),
                        ),
                    ],
                    builder: (context, focus, toggle) =>
                        button(l.splitAfter, toggle),
                  ),
                if (i > 0)
                  button(
                    '↑',
                    () => change(() => lines.insert(i - 1, lines.removeAt(i))),
                  ),
                if (next != null)
                  button(
                    '↓',
                    () => change(() => lines.insert(i + 1, lines.removeAt(i))),
                  ),
                button(t.common.delete, () => change(() => lines.removeAt(i))),
              ],
              button(t.params.saveAsPreset, () => guard(() => saveStyle(line))),
              if (project!.review(i) || line.ignored)
                button(
                  line.ignored ? t.common.undo : l.ignore,
                  () => change(() => line.ignored = !line.ignored),
                ),
            ],
          ),
          if (line.takes.isNotEmpty)
            FrostDisclosure(
              title: '${l.versions} · ${line.chosen + 1}/${line.takes.length}',
              child: Column(
                children: [
                  for (final (j, v) in line.takes.indexed)
                    FrostWrap(
                      children: [
                        AudioPreviewButton(path: v.path),
                        FrostTag(
                          label: [
                            'V${j + 1}',
                            '${v.duration.toStringAsFixed(2)} s',
                            if (v.meta['role'] != null) v.meta['role'],
                            if (v.meta['context_used'] == 'audio') l.audioUsed,
                            if (v.meta['context_used'] == 'codes') l.codesUsed,
                          ].join(' · '),
                          selected: j == line.chosen,
                          onPressed: busy || !unlocked
                              ? null
                              : () => change(() => line.restore(j)),
                        ),
                        FrostTooltip(
                          message: jsonEncode(v.params),
                          child: FrostText(
                            'Seed ${v.meta["seed"] ?? "–"} · ${v.text}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final d = ref.watch(draftProvider);
    final engines = ref.watch(installedEnginesProvider).value ?? [];
    final settings = ref.watch(settingsProvider);
    final jobs = selection.toList();
    final roles = lines.map((line) => line.role).toSet();
    final offsets = timeline(lines);
    final remaining = project?.remaining ?? <Line>[];
    final retry = lines.where((e) => !e.locked && e.failure != null).toList();
    final missing = lines
        .where((e) => !e.locked && (e.take == null || e.stale))
        .toList();
    final shown = lines.indexed
        .where((e) => !reviewOnly || project!.review(e.$1))
        .toList();
    final done = lines.where((e) => e.take != null && !e.stale).length;
    return FrostPinnedChrome(
      chrome: FrostPageHeader(title: FrostText(l.title)),
      body: CustomScrollView(
        slivers: [
          const FrostChromeSpacer(),
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: FrostGap.panelInset,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: project == null
                        ? l.script
                        : p.basename(project!.folder.path),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FrostTextField(
                          controller: input,
                          minLines: 2,
                          maxLines: 6,
                          placeholder: l.placeholder,
                          enabled: !busy,
                        ),
                        const SizedBox(height: FrostGap.related),
                        FrostWrap(
                          children: [
                            SizedBox(
                              width: 180,
                              child: FrostTextField(
                                controller: actor,
                                placeholder: l.actor,
                                enabled: !busy,
                              ),
                            ),
                            FrostBadge(
                              label: d.engineId ?? t.synthesis.noEngines,
                            ),
                            FrostTag(
                              label: group ? l.group : l.independent,
                              selected: group,
                              onPressed: () => setState(() => group = !group),
                            ),
                            FrostTag(
                              label: l.lines,
                              selected: keepLines,
                              onPressed: () =>
                                  setState(() => keepLines = !keepLines),
                            ),
                            FrostTag(
                              label: l.roleLabels,
                              selected: roleLabels,
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      roleLabels = !roleLabels;
                                      previewPage = 0;
                                    }),
                            ),
                            FrostText(l.limit, role: FrostTextRole.footnote),
                            SizedBox(
                              width: 136,
                              child: FrostNumberField(
                                value: limit,
                                min: 20,
                                max: 400,
                                step: 10,
                                decimals: 0,
                                onChanged: (v) =>
                                    setState(() => limit = v.round()),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: FrostGap.related),
                        FrostWrap(
                          children: [
                            FrostButton.prominent(
                              label: project == null ? l.newProject : l.append,
                              onPressed: busy
                                  ? null
                                  : () => guard(() => append()),
                            ),
                            if (project != null)
                              button(
                                l.newProject,
                                () => guard(() => append(fresh: true)),
                              ),
                            FrostTag(
                              label: l.preview,
                              selected: showPreview,
                              onPressed: () =>
                                  setState(() => showPreview = !showPreview),
                            ),
                            button(l.importText, () => guard(importScript)),
                            button(l.open, () => guard(() => open())),
                            button(
                              l.recent,
                              () => guard(() => open(last: true)),
                            ),
                          ],
                        ),
                        const SizedBox(height: FrostGap.related),
                        FrostWrap(
                          children: [
                            FrostText(l.continuity),
                            for (final (key, label) in [
                              ('off', l.independent),
                              ('codes', l.codesMode),
                              ('audio', l.audioMode),
                            ])
                              FrostTag(
                                label: label,
                                selected: mode == key,
                                onPressed: busy
                                    ? null
                                    : () {
                                        setState(() {
                                          mode = key;
                                          project?.continuation = key;
                                        });
                                        if (project != null) save();
                                      },
                              ),
                          ],
                        ),
                        if (mode != 'off')
                          FrostText(
                            l.continuityHint,
                            role: FrostTextRole.footnote,
                          ),
                        if (showPreview)
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: input,
                            builder: (context, value, child) {
                              final parts = preview(
                                value.text.isEmpty ? d.text : value.text,
                              );
                              if (parts.isEmpty) {
                                return FrostText(t.synthesis.enterText);
                              }
                              const size = 24;
                              final page = min(
                                previewPage,
                                (parts.length - 1) ~/ size,
                              );
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FrostWrap(
                                    children: [
                                      FrostText(
                                        '${page * size + 1}–${min(parts.length, (page + 1) * size)} / ${parts.length}',
                                      ),
                                      if (page > 0)
                                        button(
                                          l.previous,
                                          () => setState(
                                            () => previewPage = page - 1,
                                          ),
                                        ),
                                      if ((page + 1) * size < parts.length)
                                        button(
                                          l.next,
                                          () => setState(
                                            () => previewPage = page + 1,
                                          ),
                                        ),
                                    ],
                                  ),
                                  for (final (i, part)
                                      in parts.indexed
                                          .skip(page * size)
                                          .take(size))
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: FrostGap.related,
                                      ),
                                      child: FrostText(
                                        [
                                          '#${i + 1}',
                                          ?part.role,
                                          part.captions
                                              .map((c) => c.trim())
                                              .join('  /  '),
                                        ].join('  ·  '),
                                        content: true,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: FrostGap.group),
                  Lab(
                    script: project,
                    disabled: busy,
                    onSelect: () => setState(() => reviewOnly = false),
                    onReview: () {
                      setState(() {});
                      save();
                    },
                  ),
                  if (lines.isNotEmpty) ...[
                    const SizedBox(height: FrostGap.group),
                    FrostWrap(
                      children: [
                        FrostBadge(
                          label:
                              '$done / ${lines.length} · ${l.selected} ${jobs.length}',
                        ),
                        if (offsets.length == lines.length + 1)
                          FrostBadge(
                            label: '${l.totalTime} ${stamp(offsets.last)}',
                          ),
                        button(
                          l.all,
                          () => setState(() {
                            final all = lines.every((e) => e.selected);
                            for (final line in lines) {
                              line.selected = !all;
                            }
                          }),
                        ),
                        if (roles.length > 1)
                          FrostMenuAnchor(
                            entries: [
                              for (final role in roles)
                                FrostMenuAction(
                                  role,
                                  onSelected: () => setState(() {
                                    reviewOnly = false;
                                    for (final line in lines) {
                                      line.selected =
                                          !line.locked && line.role == role;
                                    }
                                  }),
                                ),
                            ],
                            builder: (context, focus, toggle) =>
                                button(l.selectRole, toggle),
                          ),
                        button(
                          l.assign,
                          jobs.isEmpty ? null : () => guardAssign(jobs),
                        ),
                        FrostMenuAnchor(
                          entries: [
                            for (final e in engines)
                              for (final preset in settings.presets(e.id))
                                if (preset.params['_preview']
                                    case final String clip
                                    when File(clip).existsSync())
                                  FrostMenuAction(
                                    '▶ ${styleLabel(preset)}',
                                    onSelected: () => ref
                                        .read(playbackProvider.notifier)
                                        .toggle(clip),
                                  ),
                            for (final e in engines)
                              for (final preset in settings.presets(e.id))
                                FrostMenuAction(
                                  '${e.name} · ${styleLabel(preset)}',
                                  onSelected: () async {
                                    final current = project;
                                    final style = await openStyle(
                                      ref,
                                      e.id,
                                      preset,
                                    );
                                    if (style == null ||
                                        !mounted ||
                                        current != project) {
                                      return;
                                    }
                                    change(() {
                                      for (final line in jobs) {
                                        line.assign(
                                          e.id,
                                          style.name,
                                          style.params,
                                        );
                                      }
                                    });
                                  },
                                ),
                            FrostMenuAction(
                              t.params.saveAsPreset,
                              onSelected: () =>
                                  guard(() => saveStyle(jobs.first)),
                            ),
                          ],
                          builder: (context, focus, toggle) => button(
                            t.params.presets,
                            jobs.isEmpty ? null : toggle,
                          ),
                        ),
                        button(t.common.undo, undo.isEmpty ? null : revert),
                        if (lines.any((line) => line.canAlign))
                          button(
                            l.acceptBatch,
                            () => change(() {
                              for (final line in lines) {
                                line.acceptAlignment();
                              }
                            }),
                          ),
                        if (lines.any(
                          (line) => !line.locked && line.needsReview,
                        ))
                          button(
                            l.selectReview,
                            () => setState(() {
                              for (final line in lines) {
                                line.selected =
                                    !line.locked && line.needsReview;
                              }
                              reviewOnly = true;
                            }),
                          ),
                        if (mode == 'off')
                          FrostTag(
                            label: l.batchVoices,
                            selected: batchVoices,
                            onPressed: busy
                                ? null
                                : () => setState(
                                    () => batchVoices = !batchVoices,
                                  ),
                          ),
                        FrostTag(
                          label: l.review,
                          selected: reviewOnly,
                          onPressed: () =>
                              setState(() => reviewOnly = !reviewOnly),
                        ),
                      ],
                    ),
                    FrostWrap(
                      children: [
                        if (busy) ...[
                          FrostText(progress),
                          if (request != null && remaining.length > 1)
                            FrostButton.plain(
                              label: paused ? l.pausing : l.pauseAfter,
                              onPressed: paused
                                  ? null
                                  : () => setState(() => paused = true),
                            ),
                          if (request != null)
                            FrostButton.plain(
                              label: t.common.cancel,
                              onPressed: cancel,
                            ),
                        ] else ...[
                          if (remaining.isNotEmpty) ...[
                            button(
                              '${l.resumeQueue} (${remaining.length})',
                              () => guard(() => generate(remaining)),
                            ),
                            button(
                              l.clearQueue,
                              () => change(() {
                                for (final line in remaining) {
                                  line.pending = false;
                                }
                              }),
                            ),
                          ],
                          FrostButton.prominent(
                            label: l.queue,
                            onPressed: missing.isEmpty
                                ? null
                                : () => guard(() => generate(missing)),
                          ),
                          button(
                            l.batch,
                            jobs.isEmpty
                                ? null
                                : () => guard(() => generate(jobs)),
                          ),
                          if (retry.isNotEmpty)
                            button(
                              t.frost.retry,
                              () => guard(() => generate(retry)),
                            ),
                          button(
                            l.export,
                            done == lines.length
                                ? () => guard(() => mix(lines, export: true))
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ] else if (undo.isNotEmpty)
                    button(t.common.undo, revert),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(FrostGap.panelInset),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: FrostGap.group),
                child: card(shown[i].$1, offsets),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void guardAssign(List<Line> jobs) {
    try {
      final style = draft();
      change(() {
        for (final line in jobs) {
          line.assign(style.id, style.name, style.params);
        }
      });
    } catch (e) {
      FrostToast.error(errorText(e));
    }
  }
}
