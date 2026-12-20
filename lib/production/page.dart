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
import 'package:tts_studio/shared/section_card.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/synthesis/logic.dart';
import 'package:tts_studio/synthesis/page.dart' show askPresetName;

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
  bool showPreview = false;
  bool batchVoices = false;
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
    undo.add(jsonEncode(lines));
    if (undo.length > 30) undo.removeAt(0);
    setState(action);
    save();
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
      undo.clear();
      reviewOnly = false;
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
    if (id == null) throw StateError(t.synthesis.engineNotReady);
    final desc = ref.read(engineDescriptionProvider(id));
    final values = d.paramsFor(id);
    if (id == 'qwen3tts' &&
        values['semantic_reference'] == true &&
        desc != null &&
        !desc.params.any((s) => s.key == 'semantic_reference')) {
      throw StateError(t.params.unsupportedReference);
    }
    final params = desc == null ? values : requestParams(desc.params, values);
    final name = actor.text.trim();
    final role = ['voice', 'speaker_embedding', 'lora', 'reference']
        .map((k) => params[k])
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    return (
      id: id,
      name: name.isEmpty ? (role == null ? id : p.basename(role)) : name,
      params: params,
    );
  }

  List<List<String>> preview(String source) {
    final d = ref.read(draftProvider);
    final engine = d.engineId;
    final chunk = engine == 'qwen3tts'
        ? (d.paramsFor(engine!)['chunk_chars'] as num?)?.toInt() ?? 120
        : null;
    return segment(
      source,
      limit: min(limit, chunk ?? limit),
      group: group,
      preserveLines: keepLines,
    );
  }

  Future<void> append({bool fresh = false}) async {
    final raw = input.text.isEmpty ? ref.read(draftProvider).text : input.text;
    if (raw.trim().isEmpty) throw FormatException(t.synthesis.enterText);
    final style = draft();
    final parts = preview(raw);
    if (fresh || project == null) {
      final dir = await FilePicker.pickDirectory(
        dialogTitle: t.production.newProject,
      );
      if (dir == null) return;
      await use(Script(Directory(p.join(dir.toFilePath(), 'Studio-$uid'))));
    }
    for (final l in lines) {
      l.selected = false;
    }
    lines.addAll(
      parts.map(
        (captions) => Line(captions, style.id, style.name, style.params),
      ),
    );
    showPreview = false;
    input.clear();
    save();
  }

  Future<void> generate(List<Line> jobs, {Json? assisted}) async {
    assert(assisted == null || jobs.length == 1);
    if (jobs.isEmpty) return;
    undo.add(jsonEncode(lines));
    final queue = batchVoices ? schedule(jobs) : jobs;
    for (final (i, line) in queue.indexed) {
      if (cancelled || !mounted) break;
      if (line.locked) continue;
      final id = 'studio-$uid';
      setState(() {
        request = id;
        progress = '${i + 1} / ${jobs.length}  ·  #${lines.indexOf(line) + 1}';
      });
      try {
        final outcome = await core.synthesize(
          requestId: id,
          engineId: line.engine,
          text: line.text,
          paramsJson: jsonEncode(assisted ?? line.params),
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
        line.takes.add(
          Take(path, line.text, entry.durationSecs, params, {
            ...meta,
            if (assisted != null) 'standalone': {...line.params},
            'captions': [...line.captions],
            'engine': line.engine,
            'role': line.role,
          }),
        );
        line.choose(line.takes.length - 1);
      } catch (e) {
        line.failure = errorText(e);
      }
      project!.save();
    }
  }

  void cancel() {
    cancelled = true;
    if (request != null) core.cancelSynthesis(requestId: request!);
  }

  Future<void> split(int i) async {
    final line = lines[i];
    final take = line.take;
    final before = jsonEncode(lines);
    final previousCuts = line.cuts;
    final clips = take != null && !line.stale
        ? await splitAudio(line, project!.folder)
        : null;
    final rest = line.splitAt(1);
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
              ..remove('alignment')
              ..remove('captionCuts')
              ..remove('review')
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
    if (clips != null && previousCuts.length > 1) {
      rest.setCuts([
        for (final t in previousCuts.skip(1)) t - previousCuts.first,
      ]);
    }
    undo.add(before);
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
    final duration = line.take?.duration;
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
                  String suggestion = '';
                  if (duration != null) {
                    try {
                      final timing = lineTiming(
                        duration,
                        fx,
                        line.captions.length,
                        last: line == lines.last,
                      );
                      suggestion =
                          '${duration.toStringAsFixed(2)} s → ${timing.speed.toStringAsFixed(2)}× + ${timing.pause.toStringAsFixed(2)} s';
                    } on RangeError {
                      suggestion = l.tooFar;
                    }
                  }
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
                          number('pause', l.pause, .25, 0, 5, .05),
                          number('target', l.target, 0, 0, 600, .1),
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
                      if (suggestion.isNotEmpty) FrostText(suggestion),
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
            if (captions.isEmpty) throw FormatException(t.synthesis.enterText);
            final points = cuts.text.trim().isEmpty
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
              throw FormatException(l.badRange);
            }
            if (duration != null) {
              lineTiming(
                duration,
                fx,
                captions.length,
                last: line == lines.last,
              );
            }
            change(() {
              if (captions.join('\n') !=
                  line.captions.map((s) => s.trim()).join('\n')) {
                line.captions = [
                  for (final (i, s) in captions.indexed)
                    if (i > 0 && RegExp(r'[a-zA-Z0-9]').hasMatch(s[0]))
                      ' $s'
                    else
                      s,
                ];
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
    final name = await askPresetName(context);
    if (name == null || !mounted) return;
    final settings = ref.read(settingsProvider);
    final presets = settings.presets(line.engine);
    if (presets.any((s) => s.name == name)) {
      throw FormatException(t.production.duplicate);
    }
    await ref
        .read(settingsProvider.notifier)
        .save(
          settings.withPresets(line.engine, [
            ...presets,
            Preset(
              name: name,
              params: {
                ...line.params,
                '_mix': line.effects,
                if (line.take != null) '_preview': line.take!.path,
              },
            ),
          ]),
        );
    FrostToast.success(t.params.presetSaved(name: name));
  }

  Widget button(String label, VoidCallback? action) => FrostButton.plain(
    label: label,
    size: FrostControlSize.compact,
    onPressed: busy ? null : action,
  );
  Widget card(int i) {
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
                      ? jsonList(take?.meta['review']).join(' · ')
                      : l.estimated));
    final next = i + 1 < lines.length ? lines[i + 1] : null;
    final assisted = i == 0 ? null : line.assistedBy(lines[i - 1]);
    final unlocked = !line.locked;
    return SectionCard(
      title: '#${i + 1}  ·  ${line.role}  /  ${line.engine}$duration',
      footnote: line.needsReview ? warning : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FrostText(line.text, content: true),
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
                    : () => change(() => line.locked = !line.locked),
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
              if (unlocked) ...[
                button(l.edit, () => edit(line)),
                if (line.canAlign)
                  button(l.acceptCuts, () => change(line.acceptAlignment)),
                button(
                  take == null ? t.synthesis.generate : l.redo,
                  () => guard(() => generate([line])),
                ),
                if (assisted != null)
                  button(
                    l.assisted,
                    () => guard(() => generate([line], assisted: assisted)),
                  ),
                if (next != null && line.compatible(next))
                  button(l.merge, () => change(() => project!.merge(i))),
                if (line.captions.length > 1)
                  button(l.split, () => guard(() => split(i))),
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
              if (line.needsReview || line.ignored)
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
                          label:
                              'V${j + 1} · ${v.duration.toStringAsFixed(2)} s · ${v.meta["role"] ?? ""}',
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
    final retry = lines.where((e) => !e.locked && e.failure != null).toList();
    final missing = lines
        .where((e) => !e.locked && (e.take == null || e.stale))
        .toList();
    final shown = lines.indexed
        .where((e) => !reviewOnly || e.$2.needsReview)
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
                            button(l.open, () => guard(() => open())),
                            button(
                              l.recent,
                              () => guard(() => open(last: true)),
                            ),
                          ],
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
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (i, captions) in parts.indexed)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: FrostGap.related,
                                      ),
                                      child: FrostText(
                                        '#${i + 1}  ·  ${captions.map((c) => c.trim()).join("  /  ")}',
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
                        button(
                          l.all,
                          () => setState(() {
                            final all = lines.every((e) => e.selected);
                            for (final line in lines) {
                              line.selected = !all;
                            }
                          }),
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
                                    case final String clip)
                                  FrostMenuAction(
                                    '▶ ${preset.name}',
                                    onSelected: () => ref
                                        .read(playbackProvider.notifier)
                                        .toggle(clip),
                                  ),
                            for (final e in engines)
                              for (final preset in settings.presets(e.id))
                                FrostMenuAction(
                                  '${e.name} · ${preset.name}',
                                  onSelected: () => change(() {
                                    for (final line in jobs) {
                                      line.assign(
                                        e.id,
                                        preset.name,
                                        preset.params,
                                      );
                                    }
                                  }),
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
                        FrostTag(
                          label: l.batchVoices,
                          selected: batchVoices,
                          onPressed: busy
                              ? null
                              : () =>
                                    setState(() => batchVoices = !batchVoices),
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
                          if (request != null)
                            FrostButton.plain(
                              label: t.common.cancel,
                              onPressed: cancel,
                            ),
                        ] else ...[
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
                child: card(shown[i].$1),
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
