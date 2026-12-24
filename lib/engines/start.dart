import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/src/rust/api/engines.dart' as core;
import 'package:tts_studio/src/rust/api/problem.dart';

/// Whether an engine may start now. Within the running limit, engines that
/// have to stop first are stopped silently when idle; if any is busy, the user
/// confirms, because stopping it cancels its requests.
Future<bool> confirmEngineStart(BuildContext context, String id) async {
  final busy = (await core.startConflicts(id: id))
      .where((engine) => engine.busy)
      .map((engine) => engine.name)
      .toList();
  if (busy.isEmpty) return true;
  if (!context.mounted) return false;
  return showFrostConfirm(
    context: context,
    title: t.engines.stopBusyTitle,
    message: t.engines.stopBusyMessage(
      names: busy.join(t.common.listSeparator),
    ),
    confirmLabel: t.engines.stopAndStart,
  );
}

/// Starts an engine on the user's request.
Future<void> requestEngineStart(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  try {
    if (!await confirmEngineStart(context, id)) return;
    await ref.read(engineStatesProvider.notifier).start(id);
  } catch (error) {
    // A known failure is the engine's state, which the page shows.
    if (error is Problem && error.code != ProblemCode.other) return;
    FrostToast.error(errorText(error));
  }
}
