// language_service.dart
import 'package:shared_preferences/shared_preferences.dart';

class LanguageService {
  static const String _key = 'app_language';
  static const String defaultLang = 'en';

  // Internal codes
  static const String english = 'en';
  static const String cantonese = 'zh_HK';
  static const String mandarin = 'zh_CN';

  static Future<String> getCurrentLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) ?? defaultLang;
  }

  static Future<void> setLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, lang);
  }

  static String getTtsLanguage(String lang) {
    switch (lang) {
      case cantonese: return 'zh-HK';
      case mandarin:  return 'zh-CN';
      default:        return 'en-US';
    }
  }

  static String getDisplayName(String lang) {
    switch (lang) {
      case cantonese: return '繁體中文 (Cantonese)';
      case mandarin:  return '簡體中文 (Mandarin)';
      default:        return 'English';
    }
  }
}