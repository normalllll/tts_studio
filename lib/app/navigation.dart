import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/jianying.dart' show injectorAvailable;

/// The shell's destinations, in sidebar order.
enum Destination {
  synthesis,
  production,
  engines,
  models,
  library,
  jianying,
  history,
  settings;

  String get label => switch (this) {
    Destination.synthesis => t.app.synthesis,
    Destination.production => t.production.title,
    Destination.engines => t.app.engines,
    Destination.models => t.models.title,
    Destination.library => t.app.library,
    Destination.jianying => t.app.jianying,
    Destination.history => t.app.history,
    Destination.settings => t.app.settings,
  };
}

class DestinationController extends Notifier<Destination> {
  @override
  Destination build() => Destination.synthesis;

  void go(Destination destination) => state = destination;
}

/// The destinations this copy of the app offers, in sidebar order. Jianying
/// needs an injector that not every package includes.
final visibleDestinationsProvider = Provider<List<Destination>>((_) {
  final jianying = injectorAvailable();
  return [
    for (final destination in Destination.values)
      if (destination != Destination.jianying || jianying) destination,
  ];
});

/// Whether the sidebar shows its labels where the window has room for them;
/// the user's last choice, expanded before there is one. Null until read.
class SidebarExpanded extends Notifier<bool?> {
  static const _key = 'sidebarExpanded';

  @override
  bool? build() {
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        if (ref.mounted) state = prefs.getBool(_key) ?? true;
      }),
    );
    return null;
  }

  void save(bool expanded) => unawaited(
    SharedPreferences.getInstance().then(
      (prefs) => prefs.setBool(_key, expanded),
    ),
  );
}

final sidebarExpandedProvider = NotifierProvider<SidebarExpanded, bool?>(
  SidebarExpanded.new,
);

/// The destination the shell shows. Pages switch it for cross-page actions
/// (open an engine's settings, reuse a history entry).
final destinationProvider =
    NotifierProvider<DestinationController, Destination>(
      DestinationController.new,
    );
