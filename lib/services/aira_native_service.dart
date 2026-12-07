import 'package:flutter/services.dart';

class AiraNativeService {
  static const MethodChannel _channel =
      MethodChannel('com.privateagent/aira_native');
  static const EventChannel _whatsappChannel =
      EventChannel('com.privateagent/whatsapp_events');
  static const EventChannel _callChannel =
      EventChannel('com.privateagent/call_events');

  static Stream<Map<String, dynamic>> get whatsappEvents =>
      _whatsappChannel.receiveBroadcastStream().map(
            (event) => Map<String, dynamic>.from(event as Map),
          );

  static Stream<Map<String, dynamic>> get callEvents =>
      _callChannel.receiveBroadcastStream().map(
            (event) => Map<String, dynamic>.from(event as Map),
          );

  // --- Voice Auth ---
  static Future<bool> hasEnrolledVoice() async {
    return await _channel.invokeMethod<bool>('hasEnrolledVoice') ?? false;
  }

  static Future<bool> isVoiceLockEnabled() async {
    return await _channel.invokeMethod<bool>('isVoiceLockEnabled') ?? false;
  }

  static Future<void> setVoiceLockEnabled(bool enabled) async {
    await _channel.invokeMethod('setVoiceLockEnabled', {'enabled': enabled});
  }

  static Future<double> getVoiceThreshold() async {
    return await _channel.invokeMethod<double>('getVoiceThreshold') ?? 0.78;
  }

  static Future<void> setVoiceThreshold(double threshold) async {
    await _channel
        .invokeMethod('setVoiceThreshold', {'threshold': threshold});
  }

  static Future<void> clearVoiceProfile() async {
    await _channel.invokeMethod('clearVoiceProfile');
  }

  static Future<Map<String, dynamic>> enrollOwnerVoice(
      {int durationMs = 3500}) async {
    final res = await _channel
        .invokeMethod<Map>('enrollOwnerVoice', {'durationMs': durationMs});
    return Map<String, dynamic>.from(res ?? {});
  }

  static Future<Map<String, dynamic>> verifySpeaker(
      {int durationMs = 2200}) async {
    final res = await _channel
        .invokeMethod<Map>('verifySpeaker', {'durationMs': durationMs});
    return Map<String, dynamic>.from(res ?? {});
  }

  // --- Device Controls ---
  static Future<Map<String, dynamic>> toggleFlashlight({bool? enable}) async {
    final res = await _channel
        .invokeMethod<Map>('toggleFlashlight', {'enable': enable});
    return Map<String, dynamic>.from(res ?? {});
  }

  static Future<Map<String, dynamic>> setRingerMode(String mode) async {
    final res =
        await _channel.invokeMethod<Map>('setRingerMode', {'mode': mode});
    return Map<String, dynamic>.from(res ?? {});
  }

  static Future<bool> mediaControl(String action) async {
    return await _channel
            .invokeMethod<bool>('mediaControl', {'action': action}) ??
        false;
  }

  static Future<Map<String, dynamic>> toggleDnd(bool enable) async {
    final res =
        await _channel.invokeMethod<Map>('toggleDnd', {'enable': enable});
    return Map<String, dynamic>.from(res ?? {});
  }

  static Future<bool> lockScreen() async {
    return await _channel.invokeMethod<bool>('lockScreen') ?? false;
  }

  static Future<bool> openQuickSettings() async {
    return await _channel.invokeMethod<bool>('openQuickSettings') ?? false;
  }

  static Future<bool> openRecents() async {
    return await _channel.invokeMethod<bool>('openRecents') ?? false;
  }

  static Future<bool> openSystemPanel(String panel) async {
    return await _channel
            .invokeMethod<bool>('openSystemPanel', {'panel': panel}) ??
        false;
  }

  static Future<Map<String, dynamic>> getDeviceStatus() async {
    final res = await _channel.invokeMethod<Map>('getDeviceStatus');
    return Map<String, dynamic>.from(res ?? {});
  }

  // --- Call Controls ---
  static Future<Map<String, dynamic>> answerIncomingCall() async {
    final res = await _channel.invokeMethod<Map>('answerIncomingCall');
    return Map<String, dynamic>.from(res ?? {});
  }

  static Future<bool> endCall() async {
    return await _channel.invokeMethod<bool>('endCall') ?? false;
  }

  static Future<bool> setSpeakerphone(bool on) async {
    return await _channel.invokeMethod<bool>('setSpeakerphone', {'on': on}) ??
        false;
  }

  // --- Notification Listener & WhatsApp Audio Share ---
  static Future<bool> isNotificationListenerEnabled() async {
    return await _channel
            .invokeMethod<bool>('isNotificationListenerEnabled') ??
        false;
  }

  static Future<void> openNotificationListenerSettings() async {
    await _channel.invokeMethod('openNotificationListenerSettings');
  }

  static Future<Map<String, dynamic>> shareAudioToWhatsApp({
    required String filePath,
    required String senderName,
    String packageName = 'com.whatsapp',
  }) async {
    final res = await _channel.invokeMethod<Map>('shareAudioToWhatsApp', {
      'filePath': filePath,
      'senderName': senderName,
      'packageName': packageName,
    });
    return Map<String, dynamic>.from(res ?? {});
  }
}