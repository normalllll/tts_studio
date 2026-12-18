import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart' show Brightness, Color;
import 'package:frost_ui/frost_ui.dart'
    show FrostAppearance, FrostThemeMode, FrostTone, validateAccent;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/app/frost_config.dart' show studioPalettes;

import 'package:tts_studio/src/rust/api/studio.dart';

part 'logic.g.dart';

/// Loads settings, discovers engines and starts auto-start services once.
@Riverpod(keepAlive: true)
Future<Bootstrap> startup(Ref ref) => bootstrap();

/// Display mode, tones and accents, kept as one [FrostAppearance] record.
/// Dark with the default pink until the saved record is read.
@Riverpod(keepAlive: true)
class AppAppearance extends _$AppAppearance {
  static const _key = 'appearance';

  /// A display mode saved on its own, read when there is no record yet.
  static const _modeKey = 'themeMode';

  /// Set by the first change, so a slow read never overwrites it.
  var _changed = false;

  @override
  FrostAppearance build() {
    unawaited(_load());
    return FrostAppearance.initial(studioPalettes)
        .copyWith(mode: FrostThemeMode.dark);
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted || _changed) return;
    final mode =
        FrostThemeMode.values.asNameMap()[prefs.getString(_modeKey)] ??
        FrostThemeMode.dark;
    Object? record;
    try {
      record = jsonDecode(prefs.getString(_key) ?? 'null');
    } on FormatException {
      record = null;
    }
    state = FrostAppearance.fromRecord(
      record,
      studioPalettes,
      fallbackMode: mode,
    );
  }

  void setMode(FrostThemeMode mode) => _set(state.copyWith(mode: mode));

  void setTone(Brightness brightness, FrostTone tone) => _set(
    brightness == Brightness.light
        ? state.copyWith(lightTone: tone)
        : state.copyWith(darkTone: tone),
  );

  /// Applies [accent] for [brightness]; one Frost cannot make legible is
  /// refused.
  bool setAccent(Brightness brightness, Color accent, {bool custom = false}) {
    if (!validateAccent(accent, brightness, studioPalettes).canApply) {
      return false;
    }
    _set(
      brightness == Brightness.light
          ? state.copyWith(
              lightAccent: accent,
              lightCustomAccent: custom ? accent : null,
            )
          : state.copyWith(
              darkAccent: accent,
              darkCustomAccent: custom ? accent : null,
            ),
    );
    return true;
  }

  void restoreDefault(Brightness brightness) =>
      setAccent(brightness, studioPalettes.defaultAccent(brightness));

  void _set(FrostAppearance next) {
    if (next == state) return;
    _changed = true;
    state = next;
    unawaited(_save(next));
  }

  Future<void> _save(FrostAppearance value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(value.toRecord()));
  }
}

/// What the window's background is drawn with.
enum WindowBackground { mica, off }

/// The chosen window background; Mica where the system offers it.
@Riverpod(keepAlive: true)
class AppBackground extends _$AppBackground {
  static const _key = 'background';

  var _changed = false;

  @override
  WindowBackground build() {
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        final saved = WindowBackground.values
            .asNameMap()[prefs.getString(_key)];
        if (saved != null && ref.mounted && !_changed) state = saved;
      }),
    );
    return WindowBackground.mica;
  }

  Future<void> set(WindowBackground value) async {
    _changed = true;
    state = value;
    await (await SharedPreferences.getInstance()).setString(_key, value.name);
  }
}

@Riverpod(keepAlive: true)
class Gateway extends _$Gateway {
  @override
  GatewayStatus build() {
    final subscription = watchGateway().listen((status) => state = status);
    ref.onDispose(subscription.cancel);
    unawaited(
      gatewayStatus().then((status) {
        if (ref.mounted) state = status;
      }),
    );
    return const GatewayStatus(phase: GatewayPhase.stopped);
  }

  Future<void> start() => startGateway();
  Future<void> stop() => stopGateway();
}

@Riverpod(keepAlive: true)
class Logs extends _$Logs {
  static const _capacity = 3000;

  /// Engines can print hundreds of lines a second; lines are applied in
  /// batches so the list is copied and the views rebuilt at most this often.
  static const _flushInterval = Duration(milliseconds: 100);

  final _pending = <LogLine>[];
  Timer? _flush;

  @override
  List<LogLine> build() {
    var loaded = false;
    final subscription = watchLogs().listen((line) {
      _pending.add(line);
      if (loaded) _flush ??= Timer(_flushInterval, _applyPending);
    });
    ref.onDispose(() {
      subscription.cancel();
      _flush?.cancel();
    });
    unawaited(
      recentLogs().then((recent) {
        if (!ref.mounted) return;
        loaded = true;
        final last = recent.isEmpty ? BigInt.zero : recent.last.sequence;
        _pending.removeWhere((line) => line.sequence <= last);
        state = recent;
        _applyPending();
      }),
    );
    return const [];
  }

  void _applyPending() {
    _flush = null;
    if (!ref.mounted) return;
    final lines = List.of(_pending);
    _pending.clear();
    _append(lines);
  }

  void _append(List<LogLine> lines) {
    if (lines.isEmpty) return;
    final next = [...state, ...lines];
    state = next.length > _capacity
        ? next.sublist(next.length - _capacity)
        : next;
  }
}
