import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frost_ui/frost_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tts_studio/app/app.dart';
import 'package:tts_studio/app/window_placement.dart';
import 'package:tts_studio/intl/locale_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';
import 'package:tts_studio/src/rust/frb_generated.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  configurePluralRules();

  var language = AppLanguage.system;
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    language = readLanguage(prefs);
  } on Object {
    // Unreadable preferences leave the defaults in place.
  }
  applyLanguage(language);

  // The runner keeps the window hidden; prepare sizes and places it before
  // the first frame so the template rectangle is never shown.
  final window = FrostWindowController(minimumSize: windowSizing.minimumSize);
  try {
    await window.prepare(
      saved: prefs == null ? null : readWindowPlacement(prefs),
      sizing: windowSizing,
    );
  } on Object {
    // The window is still shown below, at its first-launch placement.
  }

  await RustLib.init();
  runApp(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          appLanguageProvider.overrideWith(() => LanguageController(language)),
        ],
        child: StudioApp(window: window),
      ),
    ),
  );
  await binding.waitUntilFirstFrameRasterized;
  try {
    await window.show();
  } on FrostWindowFailure {
    // Nothing more can be done without a native window.
  }
}
