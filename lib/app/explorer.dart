import 'dart:io';

import 'package:path/path.dart' as p;

/// Explorer opens Documents for any path it cannot use: forward slashes,
/// relative paths and missing targets all count. Paths therefore go in
/// absolute, with backslashes, and pointing at something that exists.
String explorerPath(String path) =>
    p.windows.normalize(File(path).absolute.path);

/// Opens [directory] in Explorer, or its nearest existing parent.
Future<void> openInExplorer(String directory) =>
    Process.run('explorer.exe', [_existing(explorerPath(directory))]);

/// Opens the folder holding [file] with the file selected. A missing file
/// opens its nearest existing parent folder instead.
Future<void> revealInExplorer(String file) {
  final path = explorerPath(file);
  if (File(path).existsSync()) {
    return Process.run('explorer.exe', ['/select,', path]);
  }
  return Process.run('explorer.exe', [_existing(p.windows.dirname(path))]);
}

/// Opens a web page in the user's browser.
Future<void> openInBrowser(String url) => Process.run('explorer.exe', [url]);

String _existing(String directory) {
  var current = directory;
  while (!Directory(current).existsSync()) {
    final parent = p.windows.dirname(current);
    if (parent == current) break;
    current = parent;
  }
  return current;
}
