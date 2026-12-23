import 'package:tts_studio/intl/translations.g.dart';

/// Where NVIDIA offers drivers, in the interface language where it has a site.
String get driverDownloads => LocaleSettings.currentLocale == AppLocale.zhCn
    ? 'https://www.nvidia.cn/drivers/'
    : 'https://www.nvidia.com/drivers/';
