import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tts_studio/intl/translations.g.dart';

const _key = 'language';

/// The chosen interface language; [system] follows the device.
enum AppLanguage {
  system,
  english,
  simplifiedChinese;

  AppLocale? get locale => switch (this) {
    AppLanguage.system => null,
    AppLanguage.english => AppLocale.en,
    AppLanguage.simplifiedChinese => AppLocale.zhCn,
  };
}

/// Gives Slang the plural rule it lacks for Chinese, which has one form for
/// every count.
void configurePluralRules() {
  LocaleSettings.setPluralResolverSync(
    language: 'zh',
    cardinalResolver: _single,
    ordinalResolver: _single,
  );
}

String _single(
  num n, {
  String? zero,
  String? one,
  String? two,
  String? few,
  String? many,
  String? other,
}) => other!;

AppLanguage readLanguage(SharedPreferences prefs) =>
    AppLanguage.values.asNameMap()[prefs.getString(_key)] ?? AppLanguage.system;

void applyLanguage(AppLanguage language) {
  final locale = language.locale;
  if (locale == null) {
    LocaleSettings.useDeviceLocaleSync();
  } else {
    LocaleSettings.setLocaleSync(locale);
  }
}

class LanguageController extends Notifier<AppLanguage> {
  LanguageController([this._initial = AppLanguage.system]);

  /// The saved choice, applied before the app is built.
  final AppLanguage _initial;

  @override
  AppLanguage build() => _initial;

  Future<void> set(AppLanguage language) async {
    applyLanguage(language);
    state = language;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, language.name);
  }
}

final appLanguageProvider = NotifierProvider<LanguageController, AppLanguage>(
  LanguageController.new,
);
