import 'package:volume_controller/volume_controller.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'aira_native_service.dart';

class SystemControlService {
  SystemControlService() {
    VolumeController().showSystemUI = false;
  }

  /// Set media volume (0-100)
  Future<String> setVolume(int level) async {
    try {
      final volume = (level / 100).clamp(0.0, 1.0);
      VolumeController().setVolume(volume);
      return 'Volume set to $level%';
    } catch (e) {
      return 'Error setting volume: $e';
    }
  }

  /// Get current volume (0-100)
  Future<int> getVolume() async {
    try {
      final volume = await VolumeController().getVolume();
      return (volume * 100).round();
    } catch (e) {
      return -1;
    }
  }

  /// Set screen brightness (0-100)
  Future<String> setBrightness(int level) async {
    try {
      final brightness = (level / 100).clamp(0.0, 1.0);
      await ScreenBrightness().setScreenBrightness(brightness);
      return 'Brightness set to $level%';
    } catch (e) {
      return 'Error setting brightness: $e';
    }
  }

  /// Get current brightness (0-100)
  Future<int> getBrightness() async {
    try {
      final brightness = await ScreenBrightness().current;
      return (brightness * 100).round();
    } catch (e) {
      return -1;
    }
  }

  Future<String> toggleFlashlight({bool? enable}) async {
    final res = await AiraNativeService.toggleFlashlight(enable: enable);
    if (res['success'] == true) {
      return res['enabled'] == true ? 'Flashlight turned on' : 'Flashlight turned off';
    }
    return 'Flashlight error: ${res['error'] ?? 'failed'}';
  }

  Future<String> setRingerMode(String mode) async {
    final res = await AiraNativeService.setRingerMode(mode);
    if (res['success'] == true) {
      return 'Ringer mode set to $mode';
    }
    if (res['needsPermission'] == true) {
      return 'Opened Do Not Disturb access settings. Please allow Aira and try again.';
    }
    return 'Ringer error: ${res['error'] ?? 'failed'}';
  }

  Future<String> mediaControl(String action) async {
    final ok = await AiraNativeService.mediaControl(action);
    return ok ? 'Media action "$action" executed' : 'Media action failed';
  }

  Future<String> toggleDnd(bool enable) async {
    final res = await AiraNativeService.toggleDnd(enable);
    if (res['success'] == true) {
      return enable ? 'Do Not Disturb enabled' : 'Do Not Disturb disabled';
    }
    if (res['needsPermission'] == true) {
      return 'Opened Do Not Disturb access settings. Please allow Aira and try again.';
    }
    return 'DND error: ${res['error'] ?? 'failed'}';
  }

  Future<String> lockScreen() async {
    final ok = await AiraNativeService.lockScreen();
    return ok ? 'Screen locked' : 'Could not lock screen (enable Accessibility service)';
  }

  Future<String> openQuickSettings() async {
    final ok = await AiraNativeService.openQuickSettings();
    return ok ? 'Opened Quick Settings' : 'Could not open Quick Settings';
  }

  Future<String> openRecents() async {
    final ok = await AiraNativeService.openRecents();
    return ok ? 'Opened Recent Apps' : 'Could not open Recent Apps';
  }

  Future<String> openSystemPanel(String panel) async {
    final ok = await AiraNativeService.openSystemPanel(panel);
    return ok ? 'Opened $panel settings panel' : 'Could not open $panel panel';
  }

  Future<String> getDeviceStatus() async {
    final status = await AiraNativeService.getDeviceStatus();
    if (status.containsKey('error')) {
      return 'Status error: ${status['error']}';
    }
    final battery = status['battery'] ?? -1;
    final charging = status['isCharging'] == true ? ' (charging)' : '';
    final ringer = status['ringerMode'] ?? 'normal';
    final torch = status['flashlightOn'] == true ? 'on' : 'off';
    return 'Battery: $battery%$charging, Ringer: $ringer, Flashlight: $torch';
  }

  Future<String> answerCall() async {
    final res = await AiraNativeService.answerIncomingCall();
    if (res['success'] == true) {
      return 'Incoming call answered on speakerphone';
    }
    return 'Could not answer call: ${res['error'] ?? 'failed'}';
  }

  Future<String> endCall() async {
    final ok = await AiraNativeService.endCall();
    return ok ? 'Call ended' : 'Could not end call';
  }

  Future<String> setSpeakerphone(bool on) async {
    final ok = await AiraNativeService.setSpeakerphone(on);
    return ok
        ? (on ? 'Speakerphone turned on' : 'Speakerphone turned off')
        : 'Could not change speakerphone';
  }
}