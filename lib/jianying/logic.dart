import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:tts_studio/src/rust/api/jianying.dart' as core;

part 'logic.g.dart';

/// Injector state, polled while a page shows it. The bridge reports state
/// only when asked, so polling is the source of truth.
@riverpod
class Injector extends _$Injector {
  Timer? _timer;

  @override
  Future<core.InjectorStatus> build() async {
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    ref.onDispose(() => _timer?.cancel());
    return core.injectorStatus();
  }

  Future<void> _refresh() async {
    try {
      final status = await core.injectorStatus();
      if (ref.mounted) state = AsyncData(status);
    } catch (error, stack) {
      if (ref.mounted) state = AsyncError(error, stack);
    }
  }

  Future<void> inject() async {
    final status = await core.startInjector();
    if (ref.mounted) state = AsyncData(status);
  }
}
