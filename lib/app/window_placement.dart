import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _placementKey = 'windowPlacement';

/// The window size the first launch asks for, and the interactive minimum.
const windowSizing = FrostWindowSizing(
  preferredSize: Size(1280, 800),
  minimumSize: Size(900, 600),
);

/// Reads the saved window placement. A missing or undecodable value is null,
/// so the window falls back to its first-launch placement.
FrostWindowPlacement? readWindowPlacement(SharedPreferences prefs) {
  final source = prefs.getString(_placementKey);
  if (source == null || source.isEmpty) return null;
  try {
    return FrostWindowPlacement.fromMap(
      jsonDecode(source) as Map<Object?, Object?>,
    );
  } on Object {
    return null;
  }
}

/// Saves the window placement whenever the debounced geometry changes, and
/// once more on [flush] before the app exits.
class WindowPlacementSaver {
  WindowPlacementSaver(this._geometry) {
    _geometry.addListener(_save);
  }

  final ValueListenable<FrostWindowGeometry?> _geometry;

  Future<void> _save() async {
    final placement = _geometry.value?.placement;
    if (placement == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_placementKey, jsonEncode(placement.toMap()));
    } on Object {
      // A failed write only loses the restored window position.
    }
  }

  Future<void> flush() => _save();

  void dispose() => _geometry.removeListener(_save);
}
