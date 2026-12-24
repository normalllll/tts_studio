import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/lab.dart';
import 'package:tts_studio/production/logic.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';

/// Checks recordings for problems: the open project's, or a folder of WAV
/// files. A project keeps its results with each recording.
class Inspection extends ChangeNotifier {
  Inspection(this.dubbing) {
    _load();
  }

  final Dubbing dubbing;

  /// Paths and options of the check, by name.
  final _fields = <String, String>{};
  static const _saved = ['python', 'root', 'asr', 'aliases', 'speaker'];

  /// Results of the folder checked last; null shows the project's.
  List<Json>? folderRows;
  var running = false;
  var onlyDoubtful = true;
  var _disposed = false;

  String value(String key) => _fields[key]?.trim() ?? '';

  /// Whether the voices of a role are compared with each other.
  bool get speaker => value('speaker') == 'true';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    for (final key in _saved) {
      final saved = prefs.getString('studio.lab.$key');
      if (saved != null) _fields.putIfAbsent(key, () => saved);
    }
    notifyListeners();
  }

  Future<void> save(Map<String, String> values) async {
    _fields.addAll(values);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    for (final MapEntry(:key, :value) in values.entries) {
      await prefs.setString('studio.lab.$key', value);
    }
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
      if (suspect(row)) row['path'],
  };

  void showProject() {
    folderRows = null;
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

  /// Checks every recording of the project. False when recordings changed
  /// meanwhile and the results no longer belong to them.
  Future<bool> checkProject() => _run(() async {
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
    final rows = await _analyze(list);
    if (dubbing.project != script || !applyReport(script, scanned, rows)) {
      return false;
    }
    folderRows = null;
    onlyDoubtful = rows.any(suspect);
    settle();
    dubbing.marked();
    return true;
  });

  /// Checks the WAV files in [folder]; a text file of the same name holds
  /// what each one says.
  Future<bool> checkFolder(String folder) => _run(() async {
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
    folderRows = await _analyze(list);
    onlyDoubtful = folderRows!.any(suspect);
    settle();
    return true;
  });

  Future<List<Json>> _analyze(List<Json> list) async {
    final aliases = value('aliases');
    Object? readings = const <String, Object?>{};
    if (aliases.isNotEmpty) {
      try {
        readings = jsonDecode(aliases);
      } on FormatException {
        throw UserMessage(t.production.badAliases);
      }
    }
    final result = await runLab(value('python'), {
      'action': 'analyze',
      'root': value('root'),
      'rows': list,
      'asr': value('asr'),
      'speaker': speaker,
      'aliases': readings,
    });
    return jsonList(result).map(jsonObject).toList();
  }

  Future<bool> _run(Future<bool> Function() check) async {
    if (running) return true;
    running = true;
    notifyListeners();
    try {
      return await check();
    } finally {
      running = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
