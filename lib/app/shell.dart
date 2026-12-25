import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/navigation.dart';
import 'package:tts_studio/engines/logic.dart';
import 'package:tts_studio/engines/models.dart';
import 'package:tts_studio/engines/page.dart';
import 'package:tts_studio/engines/selection.dart';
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
import 'package:tts_studio/settings/page.dart';
import 'package:tts_studio/shared/problem.dart' show errorText;
import 'package:tts_studio/src/rust/api/engines.dart';
import 'package:tts_studio/src/rust/api/studio.dart' as core;
import 'package:tts_studio/synthesis/page.dart';

/// The app's navigation shell around the content Navigator: the
/// destinations, the engine and gateway status in the title row and the log
/// panel at the bottom of the sidebar.
class StudioShell extends ConsumerWidget {
  const StudioShell({required this.child, super.key});
  final Widget child;

  static FrostIconData _icon(Destination destination) => switch (destination) {
    Destination.synthesis => AppIcons.generate,
    Destination.production => AppIcons.production,
    Destination.engines => AppIcons.engines,
    Destination.models => AppIcons.models,
    Destination.library => AppIcons.library,
    Destination.jianying => AppIcons.jianying,
    Destination.history => AppIcons.history,
    Destination.settings => AppIcons.settings,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(startupProvider);
    final brand = FrostShellBrand(
      icon: Image.asset('assets/app_icon.png', width: 24, height: 24),
      label: 'TTS Studio',
    );
    final expanded = ref.watch(sidebarExpandedProvider);
    if (startup is! AsyncData || expanded == null) {
      // A standalone page: no destinations, only the title row above it.
      // Its key keeps it apart from the shell below, which reads its initial
      // state only once.
      return FrostShell(
        key: const ValueKey('startup'),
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
    final destinations = ref.watch(visibleDestinationsProvider);
    final destination = ref.watch(destinationProvider);
    final errors = ref.watch(unseenLogErrorsProvider);
    final window = MediaQuery.sizeOf(context);
    final shell = FrostShell(
      brand: brand,
      destinations: [
        for (final destination in destinations)
          FrostNavDestination(
            icon: _icon(destination),
            label: destination.label,
          ),
      ],
      selectedIndex: destinations.indexOf(destination),
      atDestinationRoot: true,
      onDestinationSelected: (index) =>
          ref.read(destinationProvider.notifier).go(destinations[index]),
      canGoBack: false,
      onBack: () {},
      initiallyExpanded: expanded,
      onExpandedChanged: ref.read(sidebarExpandedProvider.notifier).save,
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
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(size: window),
          child: child,
        ),
      ),
    );
    return FrostShortcuts(
      bindings: {
        const FrostShortcut(LogicalKeyboardKey.f5): () => _refresh(ref),
      },
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: _labelsFit(context, destinations)
              ? window
              : Size(min(window.width, _railOnlyWidth), window.height),
        ),
        child: shell,
      ),
    );
  }

  /// Frost's expanded sidebar grows to 240 for its labels, 172 of it for the
  /// label itself, and cuts longer ones short. Below a window width of 1080 it
  /// shows only icons, with the labels as tooltips.
  static const _labelRoom = 172.0, _railOnlyWidth = 1079.0;

  /// Whether every destination can be read in the expanded sidebar at the
  /// current text size.
  static bool _labelsFit(BuildContext context, List<Destination> shown) {
    final style = FrostTypography.of(context).style(FrostTextRole.callout);
    return shown.every((destination) {
      final painter = TextPainter(
        text: TextSpan(text: destination.label, style: style),
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      final fits = painter.width <= _labelRoom;
      painter.dispose();
      return fits;
    });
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
        _findSpeechModel(ref);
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

Future<void> _findSpeechModel(WidgetRef ref) async {
  try {
    await ref.read(speechModelProvider.notifier).reload();
  } catch (error) {
    FrostToast.error(t.common.refreshFailed(error: errorText(error)));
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
    // The files can have been put in place by hand since the page was open.
    ref.listen(destinationProvider, (_, next) {
      if (next == Destination.models) _findSpeechModel(ref);
    });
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

/// What needs attention, in the title row: an engine that is loading, did not
/// start or cannot use the graphics card, or a service that did not start.
/// Empty while all is well.
class _TitleStatus extends ConsumerWidget {
  const _TitleStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gateway = ref.watch(gatewayProvider);
    final states = ref.watch(engineStatesProvider);
    final engines =
        ref.watch(installedEnginesProvider).value ?? const <EngineManifest>[];
    Iterable<EngineManifest> inPhase(EnginePhase phase) =>
        engines.where((engine) => states[engine.id]?.phase == phase);
    final failed = inPhase(EnginePhase.failed).firstOrNull;
    final loading = inPhase(EnginePhase.starting).firstOrNull;
    // A running engine with a problem works on the CPU instead.
    final slow = inPhase(EnginePhase.ready)
        .where((engine) => states[engine.id]?.problem != null)
        .firstOrNull;
    final (tone, label, destination) = loading != null
        ? (
            FrostStatusTone.accent,
            t.app.engineLoading(name: loading.name),
            Destination.engines,
          )
        : failed != null
        ? (
            FrostStatusTone.negative,
            t.app.engineFailed(name: failed.name),
            Destination.engines,
          )
        : gateway.phase == core.GatewayPhase.failed
        ? (FrostStatusTone.negative, t.app.gatewayFailed, Destination.settings)
        : slow != null
        ? (
            FrostStatusTone.caution,
            t.app.engineOnCpu(name: slow.name),
            Destination.engines,
          )
        : (null, '', null);
    if (tone == null) return const SizedBox.shrink();
    // The title row centres its content slot; the status sits at its end,
    // beside the window buttons.
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: FrostTooltip(
        message: destination!.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final engine = loading ?? failed ?? slow;
            if (destination == Destination.engines && engine != null) {
              unawaited(
                ref.read(engineSelectionProvider.notifier).select(engine.id),
              );
            }
            ref.read(destinationProvider.notifier).go(destination);
          },
          child: FrostStatusDot(tone: tone, label: label),
        ),
      ),
    );
  }
}
