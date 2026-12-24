import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/production/audio.dart';
import 'package:tts_studio/production/script.dart';
import 'package:tts_studio/shared/problem.dart';

/// The timing settings a line has when it sets none.
const effectDefaults = <String, Object>{
  'speed': 1.0,
  'pitch': 0.0,
  'sentence': 0.0,
  'pause': .25,
  'target': 0.0,
  'lockGaps': false,
  'normalize': false,
};

/// [effects] without the values that equal their default, so changing a value
/// and changing it back is no edit.
Json trimEffects(Json effects) => {
  for (final MapEntry(:key, :value) in effects.entries)
    if (effectDefaults[key] != (value is num ? value.toDouble() : value))
      key: value,
};

/// One caption being edited.
class CaptionField {
  CaptionField(String text)
    : _text = text,
      controller = TextEditingController(text: text),
      focus = FocusNode();

  final TextEditingController controller;
  final FocusNode focus;
  String _text;

  /// Seconds into the recording where this caption ends; null while unknown
  /// and for the last caption.
  double? cut;

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// Edits to one line that only take effect once applied.
class SegmentDraft extends ChangeNotifier {
  SegmentDraft(this.line) {
    reset();
  }

  final Line line;
  var fields = <CaptionField>[];
  Json effects = {};
  var _writing = false;

  /// Returns to what the line says now.
  void reset() {
    _replace([
      for (final (i, text) in line.captions.indexed)
        CaptionField(text.trim().replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '))
          ..cut = i < line.cuts.length ? line.cuts[i] : null,
    ]);
    effects = {...line.effects};
    notifyListeners();
  }

  void _replace(List<CaptionField> next) {
    final old = fields.where((field) => !next.contains(field)).toList();
    for (final field in next) {
      if (!fields.contains(field)) {
        field.controller.addListener(() => _edited(field));
        field.focus.onKeyEvent = (_, event) => _key(field, event);
      }
    }
    fields = next;
    // Fields still on screen let go of theirs in this frame.
    if (old.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final field in old) {
          field.dispose();
        }
      });
    }
  }

  /// A line break, typed or pasted, starts another caption.
  void _edited(CaptionField field) {
    final value = field.controller.value;
    // The caret moved, or this class writes and reports the text itself.
    if (value.text == field._text) return;
    field._text = value.text;
    if (_writing) return;
    final parts = value.text.split(RegExp(r'\r\n|\r|\n'));
    if (parts.length > 1) {
      final caret = value.selection.baseOffset.clamp(0, value.text.length);
      final before = value.text
          .substring(0, caret)
          .split(RegExp(r'\r\n|\r|\n'));
      final index = fields.indexOf(field);
      final added = [for (final part in parts.skip(1)) CaptionField(part)];
      if (added.isNotEmpty) added.last.cut = field.cut;
      field.cut = null;
      _write(field, parts.first, parts.first.length);
      _replace([
        ...fields.take(index + 1),
        ...added,
        ...fields.skip(index + 1),
      ]);
      final target = before.length - 1;
      if (target > 0) {
        _focus(added[target - 1], before.last.length);
      }
    }
    notifyListeners();
  }

  void _write(CaptionField field, String text, int caret) {
    _writing = true;
    field.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret),
    );
    _writing = false;
  }

  void _focus(CaptionField field, int caret) {
    field.controller.selection = TextSelection.collapsed(
      offset: caret.clamp(0, field.controller.text.length),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (fields.contains(field)) field.focus.requestFocus();
    });
  }

  /// The keys that cross from one caption to the next, as in a single text.
  KeyEventResult _key(CaptionField field, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final value = field.controller.value;
    final keyboard = HardwareKeyboard.instance;
    if (!value.selection.isCollapsed ||
        !value.composing.isCollapsed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final index = fields.indexOf(field);
    final caret = value.selection.baseOffset;
    final atStart = caret == 0 && index > 0;
    final atEnd = caret == value.text.length && index < fields.length - 1;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.backspace when atStart:
        _join(index - 1);
      case LogicalKeyboardKey.delete when atEnd:
        _join(index);
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowLeft
          when atStart:
        _focus(fields[index - 1], fields[index - 1].controller.text.length);
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowRight
          when atEnd:
        _focus(fields[index + 1], 0);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Makes caption [index] and the one after it one.
  void _join(int index) {
    final field = fields[index], next = fields[index + 1];
    final text = field.controller.text;
    final tail = next.controller.text;
    final gap =
        text.isNotEmpty &&
            tail.isNotEmpty &&
            _latin.hasMatch(text[text.length - 1]) &&
            _latin.hasMatch(tail[0])
        ? ' '
        : '';
    _write(field, '$text$gap$tail', text.length + gap.length);
    field.cut = next.cut;
    _replace([...fields]..removeAt(index + 1));
    _focus(field, text.length + gap.length);
    notifyListeners();
  }

  static final _latin = RegExp('[a-zA-Z0-9.,!?;:]');

  void setCut(CaptionField field, double? seconds) {
    field.cut = seconds;
    notifyListeners();
  }

  void setEffect(String key, Object value) {
    effects = {...effects, key: value};
    notifyListeners();
  }

  void clearEffects() {
    effects = {};
    notifyListeners();
  }

  List<String> get texts => [
    for (final field in fields)
      if (field.controller.text.trim() case final text when text.isNotEmpty)
        text,
  ];

  /// Whether the captions still read what the recording says, so times in it
  /// still mean the same.
  bool get matchesRecording =>
      line.done && _bare(texts.join()) == _bare(line.take!.text);

  static String _bare(String text) => text.replaceAll(RegExp(r'\s+'), '');

  bool get textChanged =>
      texts.join('\n') !=
      line.captions
          .map((c) => c.trim().replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '))
          .join('\n');

  List<double?> get _cuts {
    final spoken = [
      for (final field in fields)
        if (field.controller.text.trim().isNotEmpty) field,
    ];
    return [for (final field in spoken.take(spoken.length - 1)) field.cut];
  }

  bool get cutsChanged =>
      jsonEncode(_cuts.every((c) => c == null) ? const [] : _cuts) !=
      jsonEncode(line.cuts);

  bool get effectsChanged =>
      _sorted(trimEffects(effects)) != _sorted(trimEffects(line.effects));

  static String _sorted(Json values) => jsonEncode({
    for (final key in values.keys.toList()..sort())
      key: values[key] is num ? (values[key]! as num).toDouble() : values[key],
  });

  bool get dirty => textChanged || cutsChanged || effectsChanged;

  /// Checks the edits against the recording and writes them to the line.
  /// Throws a [UserMessage] and changes nothing when they cannot work.
  void apply({required bool last}) {
    final l = t.production;
    final captions = texts;
    if (captions.isEmpty) throw UserMessage(t.synthesis.enterText);
    final changed = textChanged;
    final edited = changed
        ? [
            for (final (i, text) in captions.indexed)
              if (i > 0 && RegExp('[a-zA-Z0-9]').hasMatch(text[0]))
                ' $text'
              else
                text,
          ]
        : line.captions;
    // Only a recording that says exactly this text keeps its times.
    final matches = line.done && line.take!.text == spoken(edited);
    final wanted = _cuts;
    var cuts = <double>[];
    if (matches && wanted.any((cut) => cut != null)) {
      if (wanted.any((cut) => cut == null)) throw UserMessage(l.cutsIncomplete);
      cuts = wanted.cast<double>();
      var previous = 0.0;
      for (final cut in cuts) {
        if (cut <= previous || cut >= line.take!.duration) {
          throw UserMessage(l.badRange);
        }
        previous = cut;
      }
    }
    final values = trimEffects(effects);
    if (matches) {
      try {
        lineTiming(line.take!.duration, values, captions.length, last: last);
      } on RangeError {
        throw UserMessage(l.tooFar);
      }
    }
    if (changed) {
      final scene = line.sceneEnd;
      line.pending = false;
      line.captions = [...edited];
      if (scene) line.captions.last += '\n\n';
    }
    line
      ..setCuts(cuts)
      ..effects = values;
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }
}
