import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/settings/models.dart';
import 'package:tts_studio/src/rust/api/studio.dart' as core;

part 'logic.g.dart';

@Riverpod(keepAlive: true)
class Settings extends _$Settings {
  Future<void> _queue = Future.value();

  @override
  StudioSettings build() => StudioSettings.fromJson(
    jsonDecode(ref.watch(startupProvider).requireValue.settingsJson),
  );

  /// Completes once the saves requested so far have been written.
  Future<void> get saved => _queue;

  /// Re-reads the document, which the gateway can also change
  /// (`PUT /jianying/settings`). Runs after pending saves.
  Future<void> reload() {
    final read = _queue.then((_) async {
      final json = await core.settingsJson();
      if (ref.mounted) state = StudioSettings.fromJson(jsonDecode(json));
    });
    _queue = read.catchError((_) {});
    return read;
  }

  /// Applies `change` to the latest settings and saves the result.
  Future<void> update(StudioSettings Function(StudioSettings) change) =>
      save(change(state));

  /// Applies `next` immediately and persists it; saves run in order so an
  /// older write can never land after a newer one. Reverts on failure.
  Future<void> save(StudioSettings next) {
    final previous = state;
    state = next;
    final write = _queue.then((_) async {
      final rescanned = await core.saveSettings(
        json: jsonEncode(next.toJson()),
      );
      if (rescanned != null && ref.mounted) {
        ref.invalidate(installedEnginesProvider);
      }
      if (next.assetDir != previous.assetDir && ref.mounted) {
        ref.invalidate(assetLibraryContentProvider);
      }
    });
    _queue = write.catchError((_) {});
    return write.catchError((Object error) {
      if (ref.mounted && identical(state, next)) state = previous;
      throw error;
    });
  }
}
