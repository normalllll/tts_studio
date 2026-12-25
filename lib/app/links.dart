import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tts_studio/intl/translations.g.dart';

/// Where NVIDIA offers drivers, in the interface language where it has a site.
String get driverDownloads => LocaleSettings.currentLocale == AppLocale.zhCn
    ? 'https://www.nvidia.cn/drivers/'
    : 'https://www.nvidia.com/drivers/';

/// The tutorial for the first speech, by the language it is written in. A
/// language without its own is offered the Chinese one, named as Chinese.
/// Without any address the application shows no tutorial entry.
const _tutorials = <AppLocale, String>{};

final tutorialsProvider = Provider<Map<AppLocale, String>>((_) => _tutorials);

/// The tutorial to offer in the interface language, null when there is none.
({String url, bool chineseOnly})? tutorialFrom(
  Map<AppLocale, String> tutorials,
) {
  final own = tutorials[LocaleSettings.currentLocale];
  if (own != null) return (url: own, chineseOnly: false);
  final chinese = tutorials[AppLocale.zhCn];
  return chinese == null ? null : (url: chinese, chineseOnly: true);
}
