import 'package:shared_preferences/shared_preferences.dart';

class PrivacyService {
  static const _incognitoKey = 'aira_privacy_incognito';
  static const _piiRedactKey = 'aira_privacy_pii_redact';
  static const _ecoModeKey = 'aira_eco_battery_mode';

  static Future<bool> isIncognitoMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_incognitoKey) ?? false;
  }

  static Future<void> setIncognitoMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_incognitoKey, enabled);
  }

  static Future<bool> isPiiRedactionEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_piiRedactKey) ?? true;
  }

  static Future<void> setPiiRedactionEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_piiRedactKey, enabled);
  }

  static Future<bool> isEcoBatteryMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_ecoModeKey) ?? true;
  }

  static Future<void> setEcoBatteryMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ecoModeKey, enabled);
  }

  /// Masks emails, phone numbers, and 4-8 digit OTPs before sending to cloud LLM.
  static String redactPii(String input) {
    var out = input;
    out = out.replaceAll(
      RegExp(r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}'),
      '[EMAIL_REDACTED]',
    );
    out = out.replaceAll(
      RegExp(r'(\+?\d[\d\s\-]{7,14}\d)'),
      '[PHONE_REDACTED]',
    );
    out = out.replaceAll(
      RegExp(r'\b\d{4,8}\b(?=\s*(?:otp|code|pin|verification))', caseSensitive: false),
      '[OTP_REDACTED]',
    );
    return out;
  }

  static Future<void> wipeLocalLogs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('chat_history');
    await prefs.remove('task_history');
    await prefs.remove('aira_built_projects_v1');
  }
}
