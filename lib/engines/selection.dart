import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The engine the Engines page shows, restored across launches. Null until the
/// user picks one: the page then asks for a choice instead of loading one.
class EngineSelection extends Notifier<String?> {
  static const _key = 'enginesSelected';

  @override
  String? build() {
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        final saved = prefs.getString(_key);
        // A choice made before loading finished wins.
        if (saved != null && ref.mounted && state == null) state = saved;
      }),
    );
    return null;
  }

  Future<void> select(String id) async {
    state = id;
    await (await SharedPreferences.getInstance()).setString(_key, id);
  }
}

final engineSelectionProvider = NotifierProvider<EngineSelection, String?>(
  EngineSelection.new,
);

/// The requested width of the Engines page's engine list, restored across
/// launches; null until loaded or chosen.
class EnginesListWidth extends Notifier<double?> {
  static const _key = 'enginesListWidth';

  @override
  double? build() {
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        final saved = prefs.getDouble(_key);
        if (saved != null && ref.mounted && state == null) state = saved;
      }),
    );
    return null;
  }

  Future<void> set(double width) async {
    state = width;
    await (await SharedPreferences.getInstance()).setDouble(_key, width);
  }
}

final enginesListWidthProvider = NotifierProvider<EnginesListWidth, double?>(
  EnginesListWidth.new,
);
