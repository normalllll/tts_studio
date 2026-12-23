import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/settings/logic.dart';
import 'package:tts_studio/shared/problem.dart';
import 'package:tts_studio/src/rust/api/problem.dart';
import 'package:tts_studio/src/rust/api/studio.dart';
import 'package:tts_studio/synthesis/logic.dart' show errorText;

/// What keeps the gateway from running, in words the user can act on.
String? gatewayError(GatewayStatus status) =>
    status.problem == null ? status.error : problemText(status.problem!);

/// The next port after [taken] that nothing uses on [host].
Future<int> freePortAfter(String host, int taken) async {
  for (var port = taken + 1; port < 65536 && port <= taken + 100; port++) {
    try {
      await (await ServerSocket.bind(host, port)).close();
      return port;
    } on SocketException {
      // Taken as well.
    }
  }
  final any = await ServerSocket.bind(host, 0);
  await any.close();
  return any.port;
}

/// Why the gateway failed, with the ways out as buttons.
class GatewayProblemBanner extends ConsumerWidget {
  const GatewayProblemBanner({required this.status, super.key});

  final GatewayStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gateway = ref.read(gatewayProvider.notifier);
    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
      } catch (error) {
        FrostToast.error(errorText(error));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostInlineBanner(
          tone: FrostBannerTone.negative,
          message: gatewayError(status) ?? t.synthesis.unknownError,
        ),
        const SizedBox(height: FrostGap.related),
        FrostWrap(
          children: [
            if (status.problem?.code == ProblemCode.portInUse)
              FrostButton.tinted(
                label: t.settings.otherPort,
                onPressed: () => run(() async {
                  final settings = ref.read(settingsProvider);
                  final port = await freePortAfter(
                    settings.gatewayHost,
                    settings.gatewayPort,
                  );
                  await ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.withGateway(port: port));
                  await gateway.start();
                  FrostToast.success(t.settings.portChanged(port: port));
                }),
              ),
            FrostButton.outlined(
              label: t.frost.retry,
              onPressed: () => run(gateway.start),
            ),
          ],
        ),
      ],
    );
  }
}
