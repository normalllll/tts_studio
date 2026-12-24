import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/widgets.dart';

/// How words are read, as rows to edit. They are saved as a JSON object of
/// words and their readings.
class Readings extends ChangeNotifier {
  Readings(String json) {
    if (json.isNotEmpty) {
      Object? saved;
      try {
        saved = jsonDecode(json);
      } on FormatException {
        // Reported below, like any other JSON that is no object.
      }
      if (saved is Map) {
        for (final MapEntry(:key, :value) in saved.entries) {
          if (value is String) rows.add(ReadingRow('$key', value));
        }
      } else {
        _problem = t.production.badAliases;
      }
    }
    if (rows.isEmpty) rows.add(ReadingRow());
  }

  final rows = <ReadingRow>[];

  /// Why the rows cannot be saved, or what was wrong with the saved ones.
  String? get problem => _problem;
  String? _problem;

  void add() {
    rows.add(ReadingRow());
    notifyListeners();
  }

  /// Removes [row]; there is always one to write in.
  void remove(ReadingRow row) {
    rows.remove(row);
    if (rows.isEmpty) rows.add(ReadingRow());
    _problem = null;
    notifyListeners();
    row.disposeLater();
  }

  /// The rows as JSON, empty without any. Null when they need a change, which
  /// [problem] then names.
  String? validate() {
    final readings = <String, String>{};
    _problem = null;
    for (final row in rows) {
      final word = row.word.text.trim(), reading = row.reading.text.trim();
      if (word.isEmpty && reading.isEmpty) continue;
      if (word.isEmpty) {
        _problem = t.production.aliasNoWord;
      } else if (readings.containsKey(word)) {
        _problem = t.production.aliasTwice(word: word);
      }
      if (_problem != null) break;
      readings[word] = reading;
    }
    notifyListeners();
    if (_problem != null) return null;
    return readings.isEmpty ? '' : jsonEncode(readings);
  }

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    super.dispose();
  }
}

class ReadingRow {
  ReadingRow([String word = '', String reading = ''])
    : word = TextEditingController(text: word),
      reading = TextEditingController(text: reading);

  final TextEditingController word, reading;
  final focus = FocusNode();

  void dispose() {
    word.dispose();
    reading.dispose();
    focus.dispose();
  }

  /// Its fields are on screen until the next frame.
  void disposeLater() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => dispose());
}

/// Edits [readings]. The rows scroll in a fixed height, so that adding or
/// removing one moves nothing around them.
class ReadingsTable extends StatefulWidget {
  const ReadingsTable(this.readings, {super.key});

  final Readings readings;

  @override
  State<ReadingsTable> createState() => _ReadingsTableState();
}

class _ReadingsTableState extends State<ReadingsTable> {
  static const _removeWidth = 36.0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _add() {
    final readings = widget.readings..add();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
      readings.rows.last.focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = t.production;
    final icons = FrostIconSet.of(context);
    Widget columns(Widget word, Widget reading, [Widget? last]) => Row(
      children: [
        Expanded(child: word),
        const SizedBox(width: FrostGap.related),
        Expanded(child: reading),
        const SizedBox(width: FrostGap.inline),
        SizedBox(width: _removeWidth, child: last),
      ],
    );
    return ListenableBuilder(
      listenable: widget.readings,
      builder: (context, _) {
        final readings = widget.readings;
        final problem = readings.problem;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FrostText(
              l.aliases,
              role: FrostTextRole.callout,
              weight: FrostTextWeight.semibold,
            ),
            const SizedBox(height: FrostGap.inline),
            Note(l.aliasesHelp),
            const SizedBox(height: FrostGap.group),
            columns(Note(l.aliasWord), Note(l.aliasReading)),
            const SizedBox(height: FrostGap.inline),
            SizedBox(
              height: 156 * textScale(context),
              child: FrostHiddenFieldLabels(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    children: [
                      for (final row in readings.rows)
                        Padding(
                          key: ObjectKey(row),
                          padding: const EdgeInsets.only(
                            bottom: FrostGap.related,
                          ),
                          child: columns(
                            FrostTextField(
                              controller: row.word,
                              focusNode: row.focus,
                              label: l.aliasWord,
                              size: FrostControlSize.compact,
                            ),
                            FrostTextField(
                              controller: row.reading,
                              label: l.aliasReading,
                              size: FrostControlSize.compact,
                            ),
                            FrostButton.icon(
                              icon: icons.delete,
                              label: l.aliasRemove,
                              size: FrostControlSize.compact,
                              onPressed: () => readings.remove(row),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: FrostGap.inline),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FrostButton(
                icon: icons.add,
                label: l.aliasAdd,
                size: FrostControlSize.compact,
                onPressed: _add,
              ),
            ),
            const SizedBox(height: FrostGap.inline),
            FixedLines(
              2,
              child: problem == null
                  ? null
                  : Note(problem, tone: FrostTextTone.negative),
            ),
          ],
        );
      },
    );
  }
}
