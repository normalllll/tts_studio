// Development-only Flutter Driver entry for the flutter-ui-automation MCP on
// Windows. Build it with `automation_build`, start it with
// `automation_session launch`. Studio resolves its settings and engines from
// the working directory, so this entry runs in the project root and uses that
// checkout's settings; operations that write (save settings, delete history,
// inject) change that data. To leave it alone, set TTS_STUDIO_DIR to another
// Studio folder and TTS_STUDIO_PREFERENCES to a JSON file that then takes the
// place of the application's stored preferences. The request `pick` answers
// the next file or folder dialog, and `resize` sets the window size. Not part
// of a release build.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:flutter_test/flutter_test.dart' show LiveWidgetController;
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:tts_studio/main.dart' as app;
import 'package:windows_file_picker/windows_file_picker.dart';

final _user = DynamicLibrary.open('user32.dll');
final _alloc = DynamicLibrary.open('ole32.dll')
    .lookupFunction<
      Pointer<Void> Function(IntPtr),
      Pointer<Void> Function(int)
    >('CoTaskMemAlloc');
final _enumWindows = _user
    .lookupFunction<
      Int32 Function(
        Pointer<NativeFunction<Int32 Function(IntPtr, IntPtr)>>,
        IntPtr,
      ),
      int Function(Pointer<NativeFunction<Int32 Function(IntPtr, IntPtr)>>, int)
    >('EnumWindows');
final _windowPid = _user
    .lookupFunction<
      Uint32 Function(IntPtr, Pointer<Uint32>),
      int Function(int, Pointer<Uint32>)
    >('GetWindowThreadProcessId');
final _className = _user
    .lookupFunction<
      Int32 Function(IntPtr, Pointer<Uint16>, Int32),
      int Function(int, Pointer<Uint16>, int)
    >('GetClassNameW');
final _foreground = _user.lookupFunction<IntPtr Function(), int Function()>(
  'GetForegroundWindow',
);
final _setWindowPos = _user
    .lookupFunction<
      Int32 Function(IntPtr, IntPtr, Int32, Int32, Int32, Int32, Uint32),
      int Function(int, int, int, int, int, int, int)
    >('SetWindowPos');
final _id = _alloc(4).cast<Uint32>();
final _name = _alloc(512).cast<Uint16>();
int _hwnd = 0;

int _visit(int handle, int _) {
  _windowPid(handle, _id);
  if (_id.value != pid) return 1;
  final length = _className(handle, _name, 256);
  final name = String.fromCharCodes(_name.asTypedList(length));
  if (name != 'FLUTTER_RUNNER_WIN32_WINDOW') return 1;
  _hwnd = handle;
  return 0;
}

int _window() {
  if (_hwnd != 0) return _hwnd;
  _enumWindows(
    Pointer.fromFunction<Int32 Function(IntPtr, IntPtr)>(_visit, 1),
    0,
  );
  return _hwnd;
}

/// Sets the window size in logical pixels without activating the window.
Future<Map<String, Object?>> _resize(Map<String, Object?> request) async {
  const noMove = 0x2, noZOrder = 0x4, noActivate = 0x10;
  final ratio = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
  _setWindowPos(
    _window(),
    0,
    0,
    0,
    ((request['width'] as num) * ratio).round(),
    ((request['height'] as num) * ratio).round(),
    noMove | noZOrder | noActivate,
  );
  return _settle(_timeout(request));
}

/// Answers file and folder dialogs with the paths queued by `pick`.
class _Picker extends FilePickerWindows {
  final queue = <String>[];

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => WindowsPlatformFile.fromPath(_next());

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _next();

  String _next() => queue.isEmpty
      ? throw StateError('No path was queued')
      : queue.removeAt(0);
}

final _picker = _Picker();

/// Preferences in a file of their own.
class _Preferences extends InMemorySharedPreferencesStore {
  _Preferences(this._file, super.data) : super.withData();

  factory _Preferences.open(File file) => _Preferences(file, {
    if (file.existsSync())
      for (final MapEntry(:key, :value) in (jsonDecode(
        file.readAsStringSync(),
      ) as Map<String, Object?>).entries)
        key: value is List ? value.cast<String>() : value!,
  });

  final File _file;

  Future<void> _save() async =>
      _file.writeAsStringSync(jsonEncode(await getAllWithPrefix('')));

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await super.setValue(valueType, key, value);
    await _save();
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    await super.remove(key);
    await _save();
    return true;
  }
}

Map<String, Object?> _state() => {
  'native': {
    'pid': pid,
    'hwnd': _window(),
    'isForeground': _foreground() == _window(),
  },
};

Future<void> _frame() async {
  WidgetsBinding.instance.scheduleForcedFrame();
  await WidgetsBinding.instance.endOfFrame.timeout(const Duration(seconds: 3));
}

Duration _timeout(Map<String, Object?> request) =>
    Duration(milliseconds: (request['settleMs'] as num?)?.toInt() ?? 3000);

/// Pumps frames until no transient (ticker) callbacks remain, so route
/// transitions and ripples are not captured midway.
Future<Map<String, Object?>> _settle(Duration timeout) async {
  final binding = WidgetsBinding.instance;
  final clock = Stopwatch()..start();
  var frames = 0;
  do {
    await _frame();
    frames++;
  } while (binding.transientCallbackCount > 0 && clock.elapsed < timeout);
  return {
    'settled': binding.transientCallbackCount == 0,
    'settleFrames': frames,
    'settleMs': clock.elapsedMilliseconds,
    'pendingTransientCallbacks': binding.transientCallbackCount,
  };
}

// Presentation probe for native window captures: a grid of dots encoding a
// per-request token, shown only while a capture holds it. Colours, grid and
// bit layout must match the decoders in flutter-ui-automation (LabProbe).
const _probeOne = Color(0xffff8fb1);
const _probeZero = Color(0xff38bdd8);
const _probeColumns = 8, _probeRows = 4;
const _probePitch = 9.0, _probeDot = 7.0;
final _probeKey = GlobalKey();
final _holds = <int, DateTime>{};
int _probe = 0;
int _holdSequence = 0;
OverlayEntry? _probeEntry;
Timer? _probeHide;

class _Probe extends StatelessWidget {
  const _Probe(this.token);
  final int token;

  Color _cell(int index) =>
      (0xa << 28 | token << 4 | 0x5) >> (31 - index) & 1 == 1
      ? _probeOne
      : _probeZero;

  @override
  Widget build(BuildContext context) => Positioned(
    right: 8,
    bottom: 8,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff111827),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: SizedBox(
            key: _probeKey,
            width: _probeColumns * _probePitch,
            height: _probeRows * _probePitch,
            child: Column(
              children: [
                for (var row = 0; row < _probeRows; row++)
                  Row(
                    children: [
                      for (var column = 0; column < _probeColumns; column++)
                        SizedBox.square(
                          dimension: _probePitch,
                          child: Padding(
                            padding: const EdgeInsets.all(
                              (_probePitch - _probeDot) / 2,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _cell(row * _probeColumns + column),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The topmost overlay of the app (the root navigator's), found by walking
/// the element tree; the probe is inserted there.
OverlayState? _rootOverlay() {
  OverlayState? found;
  void visit(Element element) {
    if (found != null) return;
    if (element is StatefulElement && element.state is OverlayState) {
      found = element.state as OverlayState;
      return;
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

void _updateProbe() {
  if (_holds.isEmpty) {
    _probeEntry?.remove();
    _probeEntry = null;
    return;
  }
  final token = _probe;
  if (_probeEntry case final entry?) {
    entry.remove();
  }
  final entry = OverlayEntry(builder: (_) => _Probe(token));
  _rootOverlay()?.insert(entry);
  _probeEntry = entry;
}

void _scheduleProbeExpiry() {
  _probeHide?.cancel();
  if (_holds.isEmpty) return;
  final next = _holds.values.reduce((a, b) => a.isBefore(b) ? a : b);
  _probeHide = Timer(next.difference(DateTime.now()), () {
    final now = DateTime.now();
    _holds.removeWhere((_, until) => !until.isAfter(now));
    _updateProbe();
    _scheduleProbeExpiry();
  });
}

Map<String, double>? _rect(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  final offset = box.localToGlobal(Offset.zero);
  return {
    'x': offset.dx,
    'y': offset.dy,
    'width': box.size.width,
    'height': box.size.height,
  };
}

Future<Map<String, Object?>> _prepareCapture(
  Map<String, Object?> request,
) async {
  final settle = request['settle'] == false
      ? null
      : await _settle(_timeout(request));
  final hold = Duration(
    milliseconds: (request['holdMs'] as num?)?.toInt() ?? 12000,
  );
  final visibleUntil = DateTime.now().add(hold);
  final holdId = ++_holdSequence;
  _probe = (_probe + 1) & 0xffffff;
  _holds[holdId] = visibleUntil;
  _updateProbe();
  _scheduleProbeExpiry();
  await _frame();
  final rect = _rect(_probeKey);
  if (rect == null) {
    throw StateError(
      'The presentation probe could not be placed in an overlay',
    );
  }
  return {
    ...?settle,
    'token': _probe,
    'hold': holdId,
    'visibleUntilMs': visibleUntil.millisecondsSinceEpoch,
    'rect': rect,
    'pixelRatio': ui.PlatformDispatcher.instance.views.first.devicePixelRatio,
    'native': _state()['native'],
  };
}

Future<Map<String, Object?>> _releaseCapture(
  Map<String, Object?> request,
) async {
  final hold = request['hold'];
  if (hold is! int) throw ArgumentError('hold must be an integer');
  if (_holds.remove(hold) != null) _updateProbe();
  _scheduleProbeExpiry();
  return {'released': hold, 'probeVisible': _holds.isNotEmpty};
}

/// Taps through Flutter's own pointer path at logical view coordinates.
Future<Map<String, Object?>> _tapAt(Map<String, Object?> request) async {
  final x = (request['x'] as num).toDouble();
  final y = (request['y'] as num).toDouble();
  final view = ui.PlatformDispatcher.instance.views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  if (!x.isFinite ||
      !y.isFinite ||
      x < 0 ||
      y < 0 ||
      x >= size.width ||
      y >= size.height) {
    throw ArgumentError('Pointer must stay inside this Flutter view');
  }
  await LiveWidgetController(WidgetsBinding.instance).tapAt(Offset(x, y));
  return _state();
}

Future<Map<String, Object?>> _screenshot(Map<String, Object?> request) async {
  final settle = request['settle'] == true
      ? await _settle(_timeout(request))
      : null;
  await _frame();
  final view = WidgetsBinding.instance.renderViews.first;
  final ratio = view.flutterView.devicePixelRatio;
  // The root layer already scales by the device pixel ratio, so capture its
  // physical bounds at 1:1 instead of scaling the logical size a second time.
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(
    Offset.zero & view.flutterView.physicalSize,
  );
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return {
      ...?settle,
      'png': base64Encode(bytes!.buffer.asUint8List()),
      'width': image.width,
      'height': image.height,
      'pixelRatio': ratio,
    };
  } finally {
    image.dispose();
  }
}

/// Shows the app at another text size than Windows is set to. The app starts
/// over in the same window when this is first used.
void _scaleText(double scale) {
  final binding = WidgetsBinding.instance;
  final view = (binding.rootElement!.widget as RootWidget).child! as View;
  final child = view.child;
  binding.attachRootWidget(
    View(
      view: view.view,
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child is Builder
              ? (child.build(context) as MediaQuery).child
              : child,
        ),
      ),
    ),
  );
}

void main() {
  enableFlutterDriverExtension(
    enableTextEntryEmulation: false,
    handler: (message) async {
      final request = jsonDecode(message!) as Map<String, Object?>;
      switch (request['command']) {
        case 'state':
          return jsonEncode(_state());
        case 'refresh':
          await _frame();
          return jsonEncode({'refreshed': true});
        case 'settle':
          return jsonEncode(await _settle(_timeout(request)));
        case 'appScreenshot':
          return jsonEncode(await _screenshot(request));
        case 'prepareCapture':
          return jsonEncode(await _prepareCapture(request));
        case 'releaseCapture':
          return jsonEncode(await _releaseCapture(request));
        case 'tapAt':
          return jsonEncode(await _tapAt(request));
        case 'pick':
          _picker.queue.add(request['path']! as String);
          return jsonEncode({'queued': _picker.queue.length});
        case 'resize':
          return jsonEncode(await _resize(request));
        case 'textScale':
          _scaleText((request['value'] as num).toDouble());
          await _frame();
          return jsonEncode(_state());
        case 'unfocus':
          FocusManager.instance.primaryFocus?.unfocus();
          await _frame();
          return jsonEncode(_state());
        default:
          throw UnsupportedError('${request['command']}');
      }
    },
  );
  // The automation launcher starts the exe in build/windows/x64/runner/Debug.
  Directory.current = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent
      .parent;
  FilePickerPlatform.instance = _picker;
  if (Platform.environment['TTS_STUDIO_PREFERENCES'] case final path?) {
    SharedPreferencesStorePlatform.instance = _Preferences.open(File(path));
  }
  app.main();
}
