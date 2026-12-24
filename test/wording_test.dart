import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _text = RegExp(r'"(?:[^"\\]|\\.)*"');
final _ellipsis = RegExp(r'(…|\.\.\.)"$');

void main() {
  test('no label ends in an ellipsis, which reads as text cut short', () {
    final files = [
      ...Directory('lib/intl')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.i18n.yaml')),
      for (final engine in Directory(
        'engines',
      ).listSync().whereType<Directory>())
        for (final name in ['engine.json', 'params.json'])
          if (File('${engine.path}/$name') case final file
              when file.existsSync())
            file,
    ];
    expect(files.length, greaterThan(5));
    final found = [
      for (final file in files)
        for (final (i, line) in file.readAsLinesSync().indexed)
          for (final text in _text.allMatches(line))
            if (_ellipsis.hasMatch(text[0]!))
              '${file.path}:${i + 1} ${text[0]}',
    ];
    expect(found, isEmpty);
  });
}
