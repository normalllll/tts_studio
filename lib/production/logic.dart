import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/choice.dart';
import 'package:tts_studio/production/draft.dart';
import 'package:tts_studio/production/inspection.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/synthesis/logic.dart';

/// What the dubbing page shows.
enum DubbingView { start, script, project, review }

/// Which segments the list shows.
enum SegmentFilter { all, unfinished, review }

/// What the play button of a segment plays.
enum ListenMode { recording, processed, neighbours }

/// Why a segment cannot be edited while a batch runs.
enum Hold {
  /// It is being generated.
  running,

  /// It is waiting to be generated.
  queued,

  /// A segment of the batch goes on from its recording.
  context,
}

/// A batch of requests being worked through. What it generates, and from
/// which recordings, is settled when it starts.
class Batch {
  Batch(this.queue, {Iterable<Line> continuing = const []})
    : _left = queue.toSet(),
      _continuing = continuing.toSet();

  final List<Line> queue;
  final Set<Line> _left, _continuing;

  int get total => queue.length;

  /// Whether [line] is still to be generated.
  bool waits(Line line) => _left.contains(line);

  /// Whether [line] goes on from the segment before it.
  bool continues(Line line) => _continuing.contains(line);

  void settle(Line line) => _left.remove(line);

  /// Position in the batch of the request running now, from 1.
  int step = 0;
  Line? line;

  /// Name of the engine being loaded; null once it speaks.
  String? loading;

  /// Stops once the running request is done.
  bool pausing = false;
  bool cancelled = false;
  String? request;
}

/// A new project's segments before they are created, or lines about to be
/// appended to the open one.
class ScriptPlan extends ChangeNotifier {
  ScriptPlan(this._limitOf) {
    input.addListener(_changed);
  }

  /// The most characters a segment of a role may have.
  final int Function(Map<String, SpeechChoice> choices) _limitOf;
  final input = TextEditingController();

  /// Longer scripts are parsed once typing pauses.
  static const _instant = 6000;
  Timer? _timer;
  String? _parsed;

  bool group = true, keepLines = true, labels = true;
  int limit = 100;

  /// Who speaks lines without a role; empty takes the default name.
  String narrator = '';

  /// What was chosen for this plan, by role.
  final choices = <String, SpeechChoice>{};

  /// The project's own name and folder, when the user chose them.
  String? name, folder;
  var units = <ScriptUnit>[];

  String get speaker =>
      narrator.trim().isEmpty ? t.production.narrator : narrator.trim();

  String roleOf(ScriptUnit unit) => unit.role ?? speaker;

  /// Segments per role, in the order they first speak.
  Map<String, int> get roles {
    final counts = <String, int>{};
    for (final unit in units) {
      counts.update(roleOf(unit), (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  void _changed() {
    if (input.text == _parsed) return;
    _timer?.cancel();
    if (input.text.length < _instant) {
      parse();
    } else {
      _timer = Timer(const Duration(milliseconds: 300), parse);
    }
  }

  void parse() {
    _timer?.cancel();
    _parsed = input.text;
    units = input.text.trim().isEmpty
        ? []
        : parseScript(
            input.text,
            limit: min(limit, _limitOf(choices)),
            group: group,
            preserveLines: keepLines,
            labels: labels,
          );
    notifyListeners();
  }

  void update(VoidCallback change) {
    change();
    parse();
  }

  void clear() {
    input.clear();
    choices.clear();
    name = folder = null;
    parse();
  }

  /// The first spoken line, short enough for a folder name.
  String get suggestedName {
    final first = units.firstOrNull?.captions.first ?? '';
    final text = first
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'[。．.，,、！!？?；;…\s]+$'), '');
    final short = text.characters.take(20).toString().trim();
    return short.isEmpty ? t.production.untitled : short;
  }

  @override
  void dispose() {
    _timer?.cancel();
    input.dispose();
    super.dispose();
  }
}

/// The dubbing project on screen: its lines, the edits to the segment in
/// view, the generation queue and undo. Widgets listen to it as a whole; the
/// list only builds the rows it shows.
class Dubbing extends ChangeNotifier {
  Dubbing(this.ref) {
    plan = ScriptPlan(
      (choices) => [
        for (final choice
            in choices.isEmpty ? [?_synthesisChoice()] : choices.values)
          requestLimit(
            choice.engine,
            choice.params,
            maximum: _maximum(choice.engine),
          ),
      ].fold(5000, min),
    );
    inspection = Inspection(this);
  }

  final Ref ref;
  late final ScriptPlan plan;
  late final Inspection inspection;
  static const _lastKey = 'production.last';
  static const _previousKey = 'production.previous';
  static const _exportKey = 'production.export';
  static const _undoLimit = 30;

  Script? project;
  var view = DubbingView.start;
  var _filter = SegmentFilter.all;
  SegmentFilter get filter => _filter;

  /// The lines a filter shows, settled when it is chosen: a line that no
  /// longer matches stays until the filter is chosen again, so the list does
  /// not move under the user while segments are generated or reviewed.
  Set<Line> _held = {};
  Set<Line> _known = {};
  var listen = ListenMode.recording;

  /// Whether the details cover the list, where they do not fit beside it.
  var detailsOpen = false;
  var timingOpen = false;

  /// Queue Qwen3 lines of one LoRA together.
  var byLora = false;

  Line? _active;
  SegmentDraft? draft;
  Batch? batch;

  /// Another operation that changes the project or writes files.
  var working = false;

  /// The last batch finished the project.
  var finished = false;

  /// Lines as they were before each change: all of them, or by position those
  /// a change during a batch touched, so undoing it keeps what the batch
  /// recorded.
  final _undo = <Object>[];
  Directory? _previews;
  String? _previewKey, _preview;

  bool get busy => batch != null || working;
  List<Line> get lines => project?.lines ?? const [];

  /// While a batch runs, only what was changed since it started.
  bool get canUndo =>
      !working &&
      _undo.isNotEmpty &&
      (batch == null || _undo.last is Map<int, String>);

  /// What keeps [line] from being edited until the batch is through with it.
  Hold? hold(Line line) {
    final run = batch;
    if (run == null) return null;
    if (identical(run.line, line)) return Hold.running;
    if (run.waits(line)) return Hold.queued;
    return _supports(line, (next) => run.waits(next) && run.continues(next))
        ? Hold.context
        : null;
  }

  /// Whether generating one of the lines that [goesOn] from the segment before
  /// it depends on [line]. Whether a recording is sound enough to go on from
  /// also depends on the one it went on from itself.
  bool _supports(Line line, bool Function(Line next) goesOn) {
    final i = lines.indexOf(line);
    bool at(int i) => i < lines.length && goesOn(lines[i]);
    return at(i + 1) || (at(i + 2) && lines[i + 1].take?.parent != null);
  }

  /// Whether the text, timing and versions of [line] can be changed now.
  bool editable(Line line) => !line.locked && !working && hold(line) == null;

  /// Whether all of [batch] can get another LoRA or reference audio now; locked
  /// ones keep theirs.
  bool assignable(Iterable<Line> batch) =>
      !working && batch.every((line) => line.locked || hold(line) == null);
  int get activeIndex => _active == null ? -1 : lines.indexOf(_active!);
  Line? get active => _active;
  bool get usesQwen => lines.any((line) => line.engine == 'qwen3tts');

  int get done => lines.where((line) => line.done).length;
  List<Line> get missing =>
      lines.where((line) => !line.locked && !line.done).toList();
  List<Line> get failed =>
      lines.where((line) => !line.locked && line.failure != null).toList();
  List<Line> get remaining => project?.remaining ?? const [];

  /// The unlocked lines among those left to review.
  List<Line> get reviewable => [
    for (final (i, line) in lines.indexed)
      if (!line.locked && project!.review(i)) line,
  ];
  List<Line> get selected =>
      lines.where((line) => line.selected && !line.locked).toList();

  bool _matches(int i, SegmentFilter by) => switch (by) {
    SegmentFilter.all => true,
    SegmentFilter.unfinished => !lines[i].done,
    SegmentFilter.review => project!.review(i),
  };

  void _filterBy(SegmentFilter by) {
    _filter = by;
    _known = lines.toSet();
    _held = {
      for (final (i, line) in lines.indexed)
        if (_matches(i, by)) line,
    };
  }

  void showOnly(SegmentFilter by) => update(() => _filterBy(by));

  /// Whether choosing the filter anew would show other segments.
  bool get filterOutdated =>
      _filter != SegmentFilter.all &&
      lines.indexed.any(
        (entry) => _matches(entry.$1, _filter) != _held.contains(entry.$2),
      );

  bool shows(int i) => _filter == SegmentFilter.all || _held.contains(lines[i]);

  int count(SegmentFilter by) => [
    for (var i = 0; i < lines.length; i++)
      if (_matches(i, by)) i,
  ].length;

  /// Indexes of the segments in the list.
  List<int> get shown => [
    for (var i = 0; i < lines.length; i++)
      if (shows(i)) i,
  ];

  /// Lines per role, in the order they first speak.
  Map<String, List<Line>> get roles {
    final result = <String, List<Line>>{};
    for (final line in lines) {
      result.putIfAbsent(line.role, () => []).add(line);
    }
    return result;
  }

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void show(DubbingView next) => update(() {
    view = next;
    if (next == DubbingView.review) inspection.settle();
  });

  SpeechChoice? _synthesisChoice() {
    try {
      return synthesisChoice(ref);
    } on UserMessage {
      return null;
    }
  }

  // ---- Files -------------------------------------------------------------

  /// The project opened last, or with [previous] the one before it.
  Future<Script?> last({bool previous = false}) async {
    final path = (await SharedPreferences.getInstance()).getString(
      previous ? _previousKey : _lastKey,
    );
    if (path == null || !File(path).existsSync()) return null;
    try {
      return Script.open(File(path));
    } on Object {
      return null;
    }
  }

  Future<void> open(Script script) async {
    if (busy) return;
    project = script;
    inspection.showProject();
    _undo.clear();
    _filterBy(SegmentFilter.all);
    byLora = finished = detailsOpen = false;
    view = DubbingView.project;
    for (final line in script.lines) {
      line.selected = false;
    }
    _activate(script.lines.firstOrNull);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.getString(_lastKey);
    if (before == script.file.path) return;
    if (before != null) await prefs.setString(_previousKey, before);
    await prefs.setString(_lastKey, script.file.path);
  }

  /// Where new projects go unless the user chooses a folder.
  String get projectsFolder {
    final root = ref.read(startupProvider).value?.studioDir ?? '';
    return p.normalize(p.absolute(p.join(root, 'user', 'projects')));
  }

  /// The settings of [role] in the plan: the ones chosen for it, the ones it has
  /// in the open project, or the synthesis page's.
  SpeechChoice? planChoice(String role) {
    final chosen = plan.choices[role];
    if (chosen != null) return chosen;
    if (project != null && _appending) {
      final line = lines.where((line) => line.role == role).firstOrNull;
      if (line != null) {
        return SpeechChoice.of(
          line,
          ref.read(choiceLibraryProvider).labelOf(line),
        );
      }
    }
    return _synthesisChoice();
  }

  bool _appending = false;

  /// Whether the script page adds to the open project.
  bool get appending => _appending && project != null;

  void openScript({required bool append}) {
    _appending = append;
    view = DubbingView.script;
    plan.parse();
    notifyListeners();
  }

  /// Creates the project, or appends to the open one, from the plan.
  Future<void> create() async {
    if (busy || plan.units.isEmpty) return;
    final choices = {
      for (final role in plan.roles.keys)
        role:
            planChoice(role) ?? (throw UserMessage(t.synthesis.engineNotReady)),
    };
    final added = [
      for (final unit in plan.units)
        _line(unit.captions, plan.roleOf(unit), choices[plan.roleOf(unit)]!),
    ];
    if (appending) {
      _remember();
      lines.addAll(added);
      save();
      _activate(added.first);
      _filterBy(SegmentFilter.all);
      finished = false;
      view = DubbingView.project;
    } else {
      final name = plan.name ?? plan.suggestedName;
      final script = Script(_free(plan.folder ?? projectsFolder, name))
        ..name = name
        ..lines.addAll(added);
      script.save();
      await open(script);
    }
    plan.clear();
    notifyListeners();
  }

  static Line _line(List<String> captions, String role, SpeechChoice choice) =>
      Line(
          captions,
          choice.engine,
          role,
          engineValues(choice.params),
          effects: jsonObject(choice.params['_mix']),
        )
        ..style = choice.params['_style'] as String?
        ..namedRole = true
        ..selected = false;

  /// A folder in [parent] that does not exist yet, named after [name].
  static Directory _free(String parent, String name) {
    final base = name
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
        .replaceAll(RegExp(r'[. ]+$'), '');
    var folder = Directory(p.join(parent, base.isEmpty ? '_' : base));
    for (var n = 2; folder.existsSync(); n++) {
      folder = Directory(p.join(parent, '$base $n'));
    }
    return folder;
  }

  void rename(String name) {
    if (project == null || name.trim().isEmpty) return;
    project!.name = name.trim();
    save();
    notifyListeners();
  }

  /// Saves the project; a failure is thrown for the caller to report, and the
  /// lines on screen stay as they are.
  void save() => project!.save();

  // ---- Editing -----------------------------------------------------------

  Object _snapshot(Iterable<Line>? touched) => batch == null || touched == null
      ? jsonEncode(lines)
      : {for (final line in touched) lines.indexOf(line): jsonEncode(line)};

  void _remember([Object? snapshot]) {
    _undo.add(snapshot ?? _snapshot(null));
    if (_undo.length > _undoLimit) _undo.removeAt(0);
  }

  /// Applies an undoable change to the project and saves it. During a batch
  /// only a change that says which lines it is [of] is made, and only while
  /// the batch needs none of them.
  void change(VoidCallback action, {Iterable<Line>? of}) {
    if (project == null || working) return;
    if (batch != null && (of == null || of.any((l) => hold(l) != null))) return;
    _remember(_snapshot(of));
    finished = false;
    action();
    _refresh();
    save();
  }

  /// Saves a change of review marks, which are not undone.
  void marked() {
    save();
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    final at = activeIndex;
    Line read(Object? v) => Line.read(project!.folder, jsonObject(v));
    switch (_undo.removeLast()) {
      case final Map<int, String> touched:
        for (final MapEntry(key: i, value: before) in touched.entries) {
          lines[i] = read(jsonDecode(before))..selected = lines[i].selected;
        }
      case final before:
        final restored = jsonList(jsonDecode(before as String))
            .map(read)
            .toList();
        lines
          ..clear()
          ..addAll(restored);
    }
    finished = false;
    _filterBy(_filter);
    if (!lines.contains(_active)) {
      _activate(lines.isEmpty ? null : lines[at.clamp(0, lines.length - 1)]);
    }
    notifyListeners();
    save();
  }

  void _activate(Line? line) {
    _active = line;
    draft?.dispose();
    draft = line == null ? null : SegmentDraft(line);
  }

  /// Follows changes to the lines: the segment in view may be gone, and the
  /// editor shows what it says now, unless its edits are to be [keep]t.
  void _refresh({bool keep = false}) {
    if (_active != null && !lines.contains(_active)) {
      _activate(lines.firstOrNull);
    } else if (_active == null && lines.isNotEmpty) {
      _activate(lines.first);
    } else if (!keep) {
      draft?.reset();
    }
    // Parts of a segment that was split stay with it.
    _held.addAll(lines.where((line) => !_known.contains(line)));
    _known = lines.toSet();
    notifyListeners();
  }

  /// Shows a segment. Unapplied edits to the one before are dropped; ask
  /// first, see `leaveSegment`.
  void select(int index, {bool open = false}) {
    if (index < 0 || index >= lines.length) return;
    if (!shows(index)) _filterBy(SegmentFilter.all);
    if (!identical(lines[index], _active)) _activate(lines[index]);
    if (open) detailsOpen = true;
    notifyListeners();
  }

  /// The segment [step] places from the active one in the list, or null.
  int? neighbour(int step) {
    final list = shown;
    if (list.isEmpty) return null;
    final at = list.indexOf(activeIndex);
    if (at < 0) {
      // The active one is filtered out: go on from where it would be.
      final after = list.indexWhere((i) => i > activeIndex);
      return step > 0
          ? (after < 0 ? null : list[after])
          : (after < 0 ? list.last : (after == 0 ? null : list[after - 1]));
    }
    final next = at + step;
    return next < 0 || next >= list.length ? null : list[next];
  }

  void applyDraft() {
    final line = _active, edits = draft;
    if (line == null || edits == null || !editable(line)) return;
    final before = _snapshot([line]);
    edits.apply(last: identical(line, lines.last));
    _remember(before);
    finished = false;
    edits.reset();
    notifyListeners();
    save();
  }

  void setSelected(Iterable<Line> chosen) {
    final set = chosen.toSet();
    for (final line in lines) {
      line.selected = !line.locked && set.contains(line);
    }
    notifyListeners();
  }

  /// How many of [batch] a change to [choice] leaves without a current
  /// recording, and how many stay because they are locked.
  ({int redo, int kept, int locked}) choiceEffect(
    List<Line> batch,
    SpeechChoice choice,
  ) {
    var redo = 0, locked = 0;
    for (final line in batch) {
      if (line.locked) {
        locked++;
      } else if (line.take != null && _differs(line, choice)) {
        redo++;
      }
    }
    return (redo: redo, kept: batch.length - redo - locked, locked: locked);
  }

  static bool _differs(Line line, SpeechChoice choice) =>
      line.engine != choice.engine ||
      jsonEncode(line.params) !=
          jsonEncode(engineValues(cleanStyle(choice.engine, choice.params)));

  void assign(List<Line> batch, SpeechChoice choice) {
    if (!assignable(batch)) throw UserMessage(t.production.heldLines);
    final free = batch.where((line) => !line.locked).toList();
    change(() {
      for (final line in free) {
        line.assign(choice.engine, choice.label, {
          ...choice.params,
          if (choice.keepsTiming) '_mix': line.effects,
        });
      }
    }, of: free);
  }

  Future<void> split(int i, int at) => _work(() async {
    final line = lines[i];
    final take = line.take;
    final before = jsonEncode(lines);
    final previousCuts = line.cuts;
    final clips = line.done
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
            ...({...take.meta}..removeWhere(
              (key, _) =>
                  key.startsWith('context_') ||
                  const {
                    '_codec',
                    'binding',
                    'listenBefore',
                    'listenAfter',
                    'accelerating',
                    'alignment',
                    'captionCuts',
                    'review',
                    'ignored',
                    'report',
                    'bad',
                    'heard',
                    'similarity',
                  }.contains(key),
            )),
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
      if (previousCuts.isNotEmpty) {
        line.setCuts(previousCuts.take(at - 1).toList());
        rest.setCuts([
          for (final cut in previousCuts.skip(at)) cut - clips.first.seconds,
        ]);
      }
    }
    rest.selected = false;
    _remember(before);
    finished = false;
    save();
  });

  Future<T> _work<T>(Future<T> Function() action) async {
    if (busy) throw StateError('busy');
    working = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      working = false;
      _refresh();
    }
  }

  // ---- Listening ---------------------------------------------------------

  /// The file [listen] plays for segment [i]; the processed ones are rendered
  /// first. Null without a recording.
  Future<String?> clip(int i, [ListenMode? mode]) async {
    final wanted = mode ?? listen;
    if (lines[i].take == null) return null;
    if (wanted == ListenMode.recording) return lines[i].take!.path;
    final part = _part(i, wanted);
    final key = _keyOf(part);
    if (key == _previewKey && File(_preview!).existsSync()) return _preview;
    final root = _previews ??= await Directory.systemTemp.createTemp(
      'studio-preview-',
    );
    final result = await exportMix(
      part,
      Directory(p.join(root.path, _uid)),
      parts: false,
      includesEnd: identical(part.last, lines.last),
    );
    // Only the newest is kept; the player may still hold the one before.
    if (_preview case final old?) {
      unawaited(
        Directory(p.dirname(old))
            .delete(recursive: true)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    _previewKey = key;
    _preview = result.path;
    return result.path;
  }

  List<Line> _part(int i, ListenMode mode) => mode == ListenMode.processed
      ? [lines[i]]
      : [
          for (final near in lines.sublist(
            max(0, i - 1),
            min(lines.length, i + 2),
          ))
            if (near.done) near,
        ];

  String _keyOf(List<Line> part) => jsonEncode([
    for (final near in part)
      [near.take!.path, near.captions, near.cuts, near.effects],
    identical(part.last, lines.last),
  ]);

  /// What [listen] plays for segment [i] as far as it is there already: the
  /// processed clip once it was rendered.
  String? readyClip(int i) {
    final take = lines[i].take;
    if (take == null || listen == ListenMode.recording) return take?.path;
    final part = _part(i, listen);
    return part.isNotEmpty && _keyOf(part) == _previewKey ? _preview : null;
  }

  // ---- Export ------------------------------------------------------------

  /// Segments whose caption boundaries the export has to guess.
  List<int> get estimated => [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].estimatedCuts) i,
  ];

  /// The folder exports go to, each in a folder of its own.
  Future<String> exportFolder() async {
    final saved = (await SharedPreferences.getInstance()).getString(_exportKey);
    final name = project!.title.replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1f]'),
      '_',
    );
    return saved == null
        ? p.join(project!.folder.path, 'exports')
        : p.join(saved, name);
  }

  /// Uses [parent] for this and later exports.
  Future<String> chooseExportFolder(String parent) async {
    await (await SharedPreferences.getInstance()).setString(_exportKey, parent);
    return exportFolder();
  }

  /// Writes the whole project below [folder] and returns the track. Stops with
  /// [ExportCancelled] once [cancelled] returns true.
  Future<String> export(String folder, {bool Function()? cancelled}) =>
      _work(() async {
        final now = DateTime.now();
        String two(int n) => n.toString().padLeft(2, '0');
        final stamp =
            '${now.year}-${two(now.month)}-${two(now.day)} '
            '${two(now.hour)}${two(now.minute)}${two(now.second)}';
        return (await exportMix(
          lines,
          _free(folder, stamp),
          cancelled: cancelled,
        )).path;
      });

  // ---- Generating --------------------------------------------------------

  int? _maximum(String id) => ref.read(engineFormProvider(id))?.maxTextChars;
  int budget(Line line) => line.limit(maximum: _maximum(line.engine));

  static String get _uid => DateTime.now().microsecondsSinceEpoch.toString();

  /// Whether [line] goes on from the segment before it when generated.
  bool _continues(Line line) {
    final i = lines.indexOf(line);
    return project!.continuation != 'off' &&
        line.engine == 'qwen3tts' &&
        i > 0 &&
        !line.sceneStart &&
        !lines[i - 1].sceneEnd &&
        lines[i - 1].engine == line.engine &&
        lines[i - 1].role == line.role;
  }

  /// Whether generating [jobs] would keep [line] from being edited.
  bool needs(List<Line> jobs, Line line) =>
      jobs.contains(line) ||
      _supports(line, (next) => jobs.contains(next) && _continues(next));

  /// Works through [jobs], loading each engine first. [allowStart] may ask the
  /// user before another engine has to stop for it.
  Future<void> generate(
    List<Line> jobs, {
    Json? assisted,
    bool independent = false,
    Future<bool> Function(String engine)? allowStart,
  }) async {
    assert(assisted == null || jobs.length == 1);
    if (busy || jobs.isEmpty || project == null) return;
    final script = project!;
    _remember();
    finished = false;
    var queue = script.queue(jobs, byLora: byLora);
    if (ref.read(settingsProvider).maxRunningEngines == 1) {
      queue = byEngine(
        queue,
        first: queue
            .map((line) => line.engine)
            .where((id) => ref.read(engineDescriptionProvider(id)) != null)
            .firstOrNull,
      );
    }
    final run = batch = Batch(
      queue,
      continuing: independent ? const [] : queue.where(_continues),
    );
    final persistent = assisted == null && !independent;
    try {
      if (persistent) {
        for (final line in queue) {
          line.pending = true;
        }
        save();
      }
      for (final (i, line) in queue.indexed) {
        if (run.pausing || run.cancelled) break;
        run
          ..step = i + 1
          ..line = line;
        notifyListeners();
        if (!await _load(run, line, allowStart)) {
          line.pending = line.pending && line.failure == null;
          save();
          break;
        }
        await _speak(run, line, assisted);
        line.pending = false;
        run.settle(line);
        save();
        if (identical(line, _active)) draft?.reset();
        notifyListeners();
      }
      if (run.cancelled && persistent) {
        for (final line in queue) {
          line.pending = false;
        }
        save();
      }
    } finally {
      batch = null;
      finished = done == lines.length && !run.cancelled;
      // Another segment may be in the middle of being edited.
      _refresh(keep: !queue.contains(_active));
    }
  }

  /// Gets the line's engine ready. False stops the batch: it was cancelled or
  /// refused, or the engine did not start, which the line then says.
  Future<bool> _load(
    Batch run,
    Line line,
    Future<bool> Function(String engine)? allowStart,
  ) async {
    final id = line.engine;
    if (ref.read(engineDescriptionProvider(id)) != null &&
        !ref.read(outdatedEnginesProvider).contains(id)) {
      return true;
    }
    if (allowStart != null && !await allowStart(id)) return false;
    if (ref.read(generationProvider) is GenerationRunning) {
      line.failure = t.production.synthesisBusy;
      return false;
    }
    run.loading = ref.read(engineManifestProvider(id))?.name ?? id;
    notifyListeners();
    final generator = ref.read(generationProvider.notifier);
    final ready = await generator.load(id);
    run.loading = null;
    if (ready != null) return !run.cancelled;
    if (ref.read(generationProvider) case GenerationFailed(:final message)) {
      line.failure = message;
      generator.dismiss();
    }
    return false;
  }

  Future<void> _speak(Batch run, Line line, Json? assisted) async {
    final script = project!;
    final id = run.request = 'studio-$_uid';
    notifyListeners();
    try {
      final index = lines.indexOf(line);
      final maxChars = budget(line);
      if (line.text.runes.length > maxChars) {
        throw UserMessage('${t.production.overLimit} ($maxChars)');
      }
      final gone = missingAsset(
        ref.read(engineDescriptionProvider(line.engine)),
        assisted ?? line.params,
      );
      if (gone != null) throw UserMessage(gone);
      final prior = await script.contextFor(
        index,
        independent: !run.continues(line),
      );
      if (run.cancelled) return;
      final outcome = await core.synthesize(
        requestId: id,
        engineId: line.engine,
        text: line.text,
        paramsJson: jsonEncode(
          assisted ?? {...line.params, '_project_context': ?prior},
        ),
      );
      final entry = outcome.entry;
      if (entry == null) return;
      ref.read(historyProvider.notifier).add(entry);
      final path = p.join(script.folder.path, '$id.wav');
      await File(entry.audioPath).copy(path);
      final original = File(p.setExtension(entry.audioPath, '.original.wav'));
      if (await original.exists()) {
        await original.copy(p.setExtension(path, '.original.wav'));
      }
      final meta = jsonObject(jsonDecode(entry.metadataJson));
      final params = jsonObject(jsonDecode(entry.paramsJson));
      await script.record(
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
    } catch (error) {
      final raw = error is Problem ? error.detail : error.toString();
      line.failure =
          raw.contains('exceed model context') ||
              raw.contains('prompt exceeds') ||
              raw.contains('text exceeds the engine limit')
          ? t.production.contextFull
          : errorText(error);
    } finally {
      run.request = null;
    }
  }

  void pause() => update(() => batch?.pausing = true);

  void cancel() {
    final run = batch;
    if (run == null || run.cancelled) return;
    run.cancelled = true;
    if (run.loading != null) ref.read(generationProvider.notifier).cancel();
    if (run.request case final id?) core.cancelSynthesis(requestId: id);
    notifyListeners();
  }

  void clearQueue() => change(() {
    for (final line in remaining) {
      line.pending = false;
    }
  });

  @override
  void dispose() {
    draft?.dispose();
    plan.dispose();
    inspection.dispose();
    if (_previews case final folder?) {
      try {
        folder.deleteSync(recursive: true);
      } on FileSystemException {
        // The player still holds a preview; the system cleans its folder.
      }
    }
    super.dispose();
  }
}

/// The dubbing page's state. It outlives the page, so a batch goes on while
/// another page is shown.
final dubbingProvider = Provider<Dubbing>((ref) {
  final dubbing = Dubbing(ref);
  ref.onDispose(dubbing.dispose);
  return dubbing;
});
