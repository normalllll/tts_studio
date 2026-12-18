import 'dart:io';

import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

/// True while the process whose id is in [marker] is a running Python interpreter.
Future<bool> _ownerIsRunning(File marker) async {
  final pid = int.tryParse(marker.readAsStringSync().trim());
  if (pid == null) return false;
  final result = Platform.isWindows
      ? await Process.run('tasklist', [
          '/FI',
          'PID eq $pid',
          '/FO',
          'CSV',
          '/NH',
        ])
      : await Process.run('ps', ['-p', '$pid', '-o', 'comm=']);
  return result.stdout.toString().toLowerCase().contains('python');
}

void main(List<String> args) async {
  await build(args, (input, output) async {
    // `tool/check.py` writes its process id to this marker while it runs `flutter test`: the
    // Dart tests use a mock bridge and never load the Rust library, so the build is skipped. The
    // marker is a hook dependency, so removing it makes the next real build run the hook again,
    // and a marker whose owner is gone is deleted and ignored.
    final skip = input.packageRoot.resolve('.dart_tool/skip-rust-build');
    output.dependencies.add(skip);
    final skipFile = File.fromUri(skip);
    if (skipFile.existsSync()) {
      if (await _ownerIsRunning(skipFile)) return;
      skipFile.deleteSync();
    }

    // Hooks run with a filtered environment, so JIANYING_NATIVE_DIR set in the shell that
    // started Flutter never reaches Cargo. tool/package.ps1 creates this marker file to build
    // without the Jianying injector; a folder without the injector DLL disables it.
    final marker = input.packageRoot.resolve('.dart_tool/no-jianying-injector');
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: 'rust',
      extraCargoEnvironmentVariables: {
        if (File.fromUri(marker).existsSync())
          'JIANYING_NATIVE_DIR': File.fromUri(marker).parent.path,
      },
    ).run(input: input, output: output);
  });
}
