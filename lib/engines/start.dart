import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// Starts an engine on the user's request. Within the running limit, engines
/// that have to stop first are stopped silently when idle; if any is busy,
/// the user confirms, because stopping it cancels its requests.
Future<void> requestEngineStart(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  try {
    final busy = (await core.startConflicts(id: id))
        .where((engine) => engine.busy)
        .map((engine) => engine.name)
        .toList();
    if (busy.isNotEmpty) {
      if (!context.mounted) return;
      final confirmed = await showFrostConfirm(
        context: context,
        title: t.engines.stopBusyTitle,
        message: t.engines.stopBusyMessage(
          names: busy.join(t.common.listSeparator),
        ),
        confirmLabel: t.engines.stopAndStart,
      );
      if (!confirmed) return;
    }
    await ref.read(engineStatesProvider.notifier).start(id);
  } catch (error) {
    FrostToast.error(errorText(error));
  }
}
