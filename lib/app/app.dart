import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:tts_studio/app/frost_config.dart';
import 'package:tts_studio/app/logic.dart';
import 'package:tts_studio/app/shell.dart';
import 'package:tts_studio/app/window_placement.dart';
import 'package:tts_studio/history/logic.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/api/studio.dart' as core;

/// The app root: Frost theme and window chrome around the shell.
class StudioApp extends ConsumerStatefulWidget {
  const StudioApp({this.window, super.key});

  /// The prepared native window. Null where there is none (widget tests); the
  /// shell then has no window caption.
  final FrostWindowController? window;

  @override
  ConsumerState<StudioApp> createState() => _StudioAppState();
}

class _StudioAppState extends ConsumerState<StudioApp> {
  late final _router = _StudioRouter();
  late final _routerConfig = RouterConfig<Object>(routerDelegate: _router);
  late final AppLifecycleListener _lifecycle;
  WindowPlacementSaver? _placement;
  Future<AppExitResponse>? _exiting;

  /// Mica support; only this rebuilds the app, not hover or focus changes of
  /// the window.
  bool _micaAvailable = false;
  bool _systemReducesTransparency = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onExitRequested: _exitRequested);
    final window = widget.window;
    if (window != null) {
      _placement = WindowPlacementSaver(window.geometry);
      window.addListener(_windowChanged);
      _micaAvailable = window.value.backdropAvailable;
      _systemReducesTransparency = window.value.reduceTransparency;
    }
  }

  AppLocale? _locale;

  /// Text is read from the global translations, which widgets do not depend
  /// on, so a language change rebuilds the whole tree; its state is kept.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = TranslationProvider.of(context).locale;
    if (_locale != null && _locale != locale) {
      void rebuild(Element element) {
        element.markNeedsBuild();
        element.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    }
    _locale = locale;
  }

  @override
  void dispose() {
    widget.window?.removeListener(_windowChanged);
    _placement?.dispose();
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  void _windowChanged() {
    final state = widget.window?.value;
    final mica = state?.backdropAvailable ?? false;
    final reduces = state?.reduceTransparency ?? false;
    if (mica == _micaAvailable && reduces == _systemReducesTransparency) return;
    setState(() {
      _micaAvailable = mica;
      _systemReducesTransparency = reduces;
    });
  }

  /// Engines own GPU memory and child processes; stop them before exiting.
  Future<AppExitResponse> _exitRequested() => _exiting ??= _shutdown();

  Future<AppExitResponse> _shutdown() async {
    await _placement?.flush();
    try {
      await ref.read(playbackProvider.notifier).stop();
      await core.shutdown().timeout(const Duration(seconds: 15));
    } catch (_) {
      // The job object still terminates engine process trees on exit.
    }
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    final mica =
        _micaAvailable &&
        !_systemReducesTransparency &&
        ref.watch(appBackgroundProvider) == WindowBackground.mica;
    return FrostScope(
      config: studioFrostConfig,
      reduceTransparency: !mica,
      child: FrostApp.router(
        config: studioFrostConfig,
        routerConfig: _routerConfig,
        title: 'TTS Studio',
        appearance: ref.watch(appAppearanceProvider),
        locale: TranslationProvider.of(context).flutterLocale,
        supportedLocales: AppLocaleUtils.supportedLocales,
        builder: (context, child) {
          final shell = StudioShell(child: child ?? const SizedBox.shrink());
          final window = widget.window;
          // The window host supplies the overlay for the title row and sidebar.
          return window == null
              ? Overlay.wrap(child: shell)
              : FrostWindowHost(
                  controller: window,
                  title: 'TTS Studio',
                  backdrop: mica
                      ? FrostWindowBackdrop.mica
                      : FrostWindowBackdrop.none,
                  child: shell,
                );
        },
      ),
    );
  }
}

/// One page: the shell's destinations. The shell switches between them by
/// index, so the router never pushes.
class _StudioRouter extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Future<void> setNewRoutePath(Object configuration) async {}

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: const [_RootPage()],
    onDidRemovePage: (_) {},
  );
}

class _RootPage extends Page<void> {
  const _RootPage() : super(key: const ValueKey('destinations'));

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) =>
        const FrostShellDestination(child: DestinationPages()),
  );
}
