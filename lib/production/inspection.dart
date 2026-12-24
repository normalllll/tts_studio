import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:frost_ui/frost_ui.dart' show FrostToast;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/status.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/models.dart'
    show ModelEntry, ModelPhase;
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/quality.dart' as core;

/// Checks recordings for problems: the open project's, or a folder of WAV
/// files. A project keeps its results with each recording. The sound is
/// always checked, what the recordings say only with the optional model.
class Inspection extends ChangeNotifier {
  Inspection(this.dubbing) {
    unawaited(_load());
    dubbing.addListener(_goOn);
    dubbing.ref.listen(speechModelProvider, (before, now) {
      if (now.value?.phase == ModelPhase.installed) unawaited(_goOn());
      if (!_disposed) notifyListeners();
    });
  }

  final Dubbing dubbing;

  static const _aliasesKey = 'studio.lab.aliases';
  static const _deviceKey = 'studio.qc.device';
  static const _pendingKey = 'studio.qc.pending';

  /// How words are read, as JSON.
  var aliases = '';

  /// What recognizes speech: `auto`, `cpu` or `cuda:N`.
  var device = 'auto';

  /// The check to do once the model is installed: the project file that was
  /// open, and the folder to check when it was not the project's recordings.
  ({String project, String? folder})? _pending;

  /// Results of the folder checked last; null shows the project's.
  List<Json>? folderRows;
  var running = false;
  core.CheckProgress? progress;

  /// Why the last check did not finish.
  Object? failure;

  /// Why the last check used the CPU although a graphics card was preferred.
  Problem? fallback;
  ({String? folder, bool basic}) _last = (folder: null, basic: false);
  var onlyDoubtful = true;
  var _disposed = false;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    aliases = prefs.getString(_aliasesKey) ?? '';
    device = prefs.getString(_deviceKey) ?? device;
    if (prefs.getString(_pendingKey) case final saved? when _pending == null) {
      final pending = jsonObject(jsonDecode(saved));
      _pending = (
        project: '${pending['project']}',
        folder: pending['folder'] as String?,
      );
      // It was installed while no project was open.
      if (model?.phase == ModelPhase.installed) await _setPending(null);
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> save({required String aliases, required String device}) async {
    this.aliases = aliases;
    this.device = device;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_aliasesKey, aliases);
    await prefs.setString(_deviceKey, device);
  }

  /// The optional model that recognizes speech; null while unknown.
  ModelEntry? get model => dubbing.ref.read(speechModelProvider).value;

  /// Whether the next check covers what the recordings say.
  bool get speech => model?.phase == ModelPhase.installed;

  /// Whether a check of this project goes on once the model is installed.
  bool get pending =>
      _pending != null && _pending!.project == dubbing.project?.file.path;

  Future<void> _setPending(({String project, String? folder})? next) async {
    _pending = next;
    final prefs = await SharedPreferences.getInstance();
    if (next == null) {
      await prefs.remove(_pendingKey);
    } else {
      await prefs.setString(
        _pendingKey,
        jsonEncode({'project': next.project, 'folder': next.folder}),
      );
    }
  }

  /// Installs the model and then checks the project, or [folder].
  Future<void> installThenCheck({String? folder}) async {
    await _setPending((project: dubbing.project!.file.path, folder: folder));
    notifyListeners();
    await install();
  }

  Future<void> install() =>
      dubbing.ref.read(speechModelProvider.notifier).install();

  /// Does the check that waited for the model, unless another project is open
  /// by now.
  Future<void> _goOn() async {
    final next = _pending;
    if (next == null || !speech) return;
    if (!pending) return _setPending(null);
    if (running || dubbing.busy) return;
    _pending = null;
    await _setPending(null);
    await check(folder: next.folder);
  }

  List<Json> get rows => folderRows ?? reviewRows(dubbing.project);

  /// The rows in view. A row marked as fine stays among the doubtful ones
  /// until they are shown anew, so the list does not move under the user.
  List<Json> get shown => onlyDoubtful
      ? [
          for (final row in rows)
            if (_held.contains(row['path'])) row,
        ]
      : rows;
  var _held = <Object?>{};

  void settle() => _held = {
    for (final row in rows)
      if (suspect(row) || unread(row)) row['path'],
  };

  void showProject() {
    folderRows = null;
    failure = fallback = null;
    show(doubtful: true);
  }

  void show({required bool doubtful}) {
    onlyDoubtful = doubtful;
    settle();
    notifyListeners();
  }

  /// Marks a recording as fine or faulty; the same mark again removes it.
  void mark(Json row, {required bool bad}) {
    final line = reviewLine(dubbing.project, row);
    final value = row['bad'] == bad ? null : bad;
    if (line != null) {
      line.take!.meta['bad'] = value;
      line.ignored = false;
      dubbing.marked();
    } else if (row['number'] == null) {
      row['bad'] = value;
    }
    notifyListeners();
  }

  void ignore(Line line) {
    line.ignored = !line.ignored;
    dubbing.marked();
    notifyListeners();
  }

  /// Checks the recordings of the project, or the WAV files in [folder]: as
  /// much as the installed models allow, or with [basic] the sound alone.
  Future<void> check({
    String? folder,
    bool basic = false,
    String? device,
  }) async {
    if (running) return;
    running = true;
    progress = failure = fallback = null;
    _last = (folder: folder, basic: basic);
    notifyListeners();
    final updates = core.watchChecks().listen((next) {
      progress = next;
      if (!_disposed) notifyListeners();
    });
    final words = speech && !basic;
    try {
      folder == null
          ? await _checkProject(words, device)
          : await _checkFolder(folder, words, device);
    } on UserMessage catch (message) {
      FrostToast.warning(message.text);
    } on Problem catch (problem) {
      switch (problem.code) {
        case ProblemCode.cancelled:
          break;
        // The model says so itself and can be repaired.
        case ProblemCode.modelNotInstalled || ProblemCode.incompleteModel:
          FrostToast.error(errorText(problem));
        default:
          failure = problem;
      }
    } catch (error) {
      failure = error;
    } finally {
      unawaited(updates.cancel());
      running = false;
      progress = null;
      if (!_disposed) notifyListeners();
      unawaited(_goOn());
    }
  }

  /// Repeats the check that failed, on another [device] if given.
  Future<void> retry({String? device}) =>
      check(folder: _last.folder, basic: _last.basic, device: device);

  /// Repeats it once the engines have given back their memory.
  Future<void> retryWithoutEngines() async {
    final engines = dubbing.ref.read(engineStatesProvider.notifier);
    for (final id in runningEngines) {
      await engines.stop(id);
      await engines.settled(id);
    }
    await retry();
  }

  List<String> get runningEngines => [
    for (final MapEntry(key: id, value: state)
        in dubbing.ref.read(engineStatesProvider).entries)
      if (isRunning(state)) id,
  ];

  void stop() => core.cancelCheck();

  Future<void> _checkProject(bool words, String? device) async {
    final script = dubbing.project!;
    final scanned = <Take>[];
    final list = <Json>[];
    for (final (i, line) in script.lines.indexed) {
      final take = line.take;
      if (take == null) continue;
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
    if (list.isEmpty) throw UserMessage(t.production.qcNoRecordings);
    final rows = await _analyze(list, words, device);
    if (dubbing.project != script || !applyReport(script, scanned, rows)) {
      throw UserMessage(t.production.changedTakes);
    }
    folderRows = null;
    onlyDoubtful = rows.any(suspect);
    settle();
    dubbing.marked();
  }

  /// A text file of the same name holds what a recording says.
  Future<void> _checkFolder(String folder, bool words, String? device) async {
    final list = <Json>[];
    await for (final file in Directory(folder).list(followLinks: false)) {
      if (file is! File || p.extension(file.path).toLowerCase() != '.wav') {
        continue;
      }
      final text = File(p.setExtension(file.path, '.txt'));
      list.add({
        'path': file.path,
        'text': await text.exists() ? await text.readAsString() : '',
      });
    }
    if (list.isEmpty) throw UserMessage(t.frost.noItems);
    list.sort((a, b) => (a['path'] as String).compareTo(b['path'] as String));
    folderRows = await _analyze(list, words, device);
    onlyDoubtful = folderRows!.any(suspect);
    settle();
  }

  Future<List<Json>> _analyze(
    List<Json> list,
    bool words,
    String? device,
  ) async {
    Object? readings = const <String, Object?>{};
    if (aliases.isNotEmpty) {
      try {
        readings = jsonDecode(aliases);
      } on FormatException {
        // Reported below, like any other JSON that is no object.
        readings = null;
      }
      if (readings is! Map) throw UserMessage(t.production.badAliases);
    }
    final report = await core.checkRecordings(
      rowsJson: jsonEncode(list),
      aliasesJson: jsonEncode(readings),
      speech: words,
      device: device ?? this.device,
    );
    fallback = report.fallback;
    return jsonList(jsonDecode(report.rowsJson)).map(jsonObject).toList();
  }

  @override
  void dispose() {
    _disposed = true;
    dubbing.removeListener(_goOn);
    if (running) stop();
    super.dispose();
  }
}
