import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tts_studio/intl/translations.g.dart';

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

/// The destination the shell shows. Pages switch it for cross-page actions
/// (open an engine's settings, reuse a history entry).
final destinationProvider =
    NotifierProvider<DestinationController, Destination>(
      DestinationController.new,
    );
