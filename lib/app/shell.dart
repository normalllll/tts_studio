import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/page.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/history/page.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/jianying/page.dart';
import 'package:tts_studio/library/logic.dart';
import 'package:tts_studio/library/page.dart';
import 'package:tts_studio/logs/log_panel.dart';
import 'package:tts_studio/models/logic.dart';
import 'package:tts_studio/models/page.dart';
import 'package:tts_studio/production/page.dart';
import 'package:tts_studio/settings/gateway_problem.dart' show gatewayError;
import 'package:tts_studio/settings/page.dart';
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/studio.dart' as core;
import 'package:tts_studio/synthesis/logic.dart' show errorText;
import 'package:tts_studio/synthesis/page.dart';

/// The app's navigation shell around the content Navigator: the
/// destinations, the engine and gateway status in the title row and the log
/// panel at the bottom of the sidebar.
class StudioShell extends ConsumerWidget {
  const StudioShell({required this.child, super.key});
  final Widget child;

  static FrostIconData _icon(Destination destination) => switch (destination) {
    Destination.synthesis => AppIcons.synthesis,
    Destination.production => studioIconSet.multiPage,
    Destination.engines => AppIcons.engines,
    Destination.models => studioIconSet.download,
    Destination.library => AppIcons.library,
    Destination.jianying => AppIcons.jianying,
    Destination.history => AppIcons.history,
    Destination.settings => AppIcons.settings,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(startupProvider);
    final brand = FrostShellBrand(
      icon: FrostIcon(AppIcons.synthesis),
      label: 'TTS Studio',
    );
    if (startup is! AsyncData) {
      // A standalone page: no destinations, only the title row above it.
      return FrostShell(
        brand: brand,
        destinations: const [],
        selectedIndex: 0,
        atDestinationRoot: true,
        onDestinationSelected: (_) {},
        canGoBack: false,
        onBack: () {},
        showsMobileNavigation: false,
        child: switch (startup) {
          AsyncError(:final error) => FrostErrorContent(
            message: t.app.startupFailed(error: errorText(error)),
            onRetry: () => ref.invalidate(startupProvider),
          ),
          _ => Center(
            child: FrostActivityIndicator(semanticLabel: t.app.starting),
          ),
        },
      );
    }
    final destination = ref.watch(destinationProvider);
    final errors = ref.watch(unseenLogErrorsProvider);
    final shell = FrostShell(
      brand: brand,
      destinations: [
        for (final destination in Destination.values)
          FrostNavDestination(
            icon: _icon(destination),
            label: destination.label,
          ),
      ],
      selectedIndex: destination.index,
      atDestinationRoot: true,
      onDestinationSelected: (index) =>
          ref.read(destinationProvider.notifier).go(Destination.values[index]),
      canGoBack: false,
      onBack: () {},
      showsMobileNavigation: true,
      // Frost's automatic rule gives a tall pointer window a bottom bar; this
      // desktop app keeps the sidebar for pointer windows.
      navigationPlacement: FrostDensity.of(context).usesPointer
          ? FrostNavigationPlacement.sidebar
          : null,
      titleBarContent: const _TitleStatus(),
      taskEntry: FrostShellTaskEntry(
        builder: (context, placement) => FrostShellTaskButton(
          icon: AppIcons.logs,
          label: t.app.logs,
          onPressed: null,
          badge: errors,
          badgeTone: FrostCountBadgeTone.negative,
        ),
        panel: FrostShellTaskPanel(
          title: t.app.logs,
          builder: (context) => const LogPanel(),
        ),
      ),
      child: child,
    );
    return FrostShortcuts(
      bindings: {
        const FrostShortcut(LogicalKeyboardKey.f5): () => _refresh(ref),
      },
      child: shell,
    );
  }

  /// F5 reloads the data of the page on screen.
  static void _refresh(WidgetRef ref) {
    switch (ref.read(destinationProvider)) {
      case Destination.history:
        ref.read(historyProvider.notifier).reload().catchError((Object error) {
          FrostToast.error(t.common.refreshFailed(error: errorText(error)));
        });
      case Destination.engines:
        ref.invalidate(installedEnginesProvider);
      case Destination.models:
        ref.read(modelsProvider.notifier).reload().catchError((Object error) {
          FrostToast.error(t.common.refreshFailed(error: errorText(error)));
        });
      case Destination.library:
        ref.read(assetLibraryContentProvider.notifier).reload().catchError((
          Object error,
        ) {
          FrostToast.error(t.common.refreshFailed(error: errorText(error)));
        });
      case Destination.production ||
          Destination.synthesis ||
          Destination.jianying ||
          Destination.settings:
        break;
    }
  }
}

/// Each destination root is built when first shown and then kept, so
/// switching keeps its state; hidden roots stop their tickers.
class DestinationPages extends ConsumerWidget {
  const DestinationPages({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final destination = ref.watch(destinationProvider);
    final go = ref.read(destinationProvider.notifier).go;
    return FrostLazyIndexedStack(
      index: destination.index,
      sizing: StackFit.expand,
      children: [
        SynthesisPage(onOpenEngines: () => go(Destination.engines)),
        const ProductionPage(),
        const EnginesPage(),
        const ModelsPage(),
        const LibraryPage(),
        // Jianying polls the injector and saves pending edits when it closes, so
        // it is built only while shown.
        destination == Destination.jianying
            ? const JianyingPage()
            : const SizedBox.shrink(),
        HistoryPage(onReused: () => go(Destination.synthesis)),
        const SettingsPage(),
      ],
    );
  }
}

/// Ready engines and the gateway, in the title row.
class _TitleStatus extends ConsumerWidget {
  const _TitleStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gateway = ref.watch(gatewayProvider);
    final ready = ref
        .watch(engineStatesProvider)
        .values
        .where((s) => s.phase == EnginePhase.ready)
        .length;
    final running = gateway.phase == core.GatewayPhase.running;
    // The title row centres its content slot; the status sits at its end,
    // beside the window buttons.
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: _statusRow(ready, gateway, running),
    );
  }

  Widget _statusRow(int ready, core.GatewayStatus gateway, bool running) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: FrostTooltip(
          message: t.app.readyEnginesHint,
          child: FrostStatusDot(
            tone: ready > 0
                ? FrostStatusTone.positive
                : FrostStatusTone.neutral,
            label: t.app.readyEngines(n: ready),
          ),
        ),
      ),
      const SizedBox(width: FrostGap.group),
      Flexible(
        child: FrostTooltip(
          message: gateway.url ?? gatewayError(gateway) ?? t.app.gateway,
          child: FrostStatusDot(
            tone: running
                ? FrostStatusTone.positive
                : gateway.phase == core.GatewayPhase.failed
                ? FrostStatusTone.negative
                : FrostStatusTone.neutral,
            label: running
                ? t.app.gatewayPort(port: gateway.port ?? 0)
                : t.app.gatewayOff,
          ),
        ),
      ),
    ],
  );
}
