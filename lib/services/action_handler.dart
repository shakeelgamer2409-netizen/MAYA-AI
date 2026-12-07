import '../models/agent_action.dart';
import '../models/chat_message.dart';
import 'app_launcher_service.dart';
import 'contacts_service.dart';
import 'communication_service.dart';
import 'alarm_service.dart';
import 'system_control_service.dart';
import 'shizuku_service.dart';
import 'screen_automation_service.dart';
import 'task_executor.dart';
import 'ai_service.dart';
import 'automation_service.dart';
import 'builder_service.dart';
import 'media_studio_service.dart';
import 'privacy_service.dart';
import 'aira_native_service.dart';

class ActionHandler {
  final AppLauncherService _appLauncher = AppLauncherService();
  final ContactsService _contacts = ContactsService();
  final CommunicationService _communication = CommunicationService();
  final AlarmService _alarm = AlarmService();
  final SystemControlService _systemControl = SystemControlService();
  final ShizukuService _shizuku = ShizukuService();
  final ScreenAutomationService _screenAutomation = ScreenAutomationService();

  ShizukuService get shizuku => _shizuku;
  ScreenAutomationService get screenAutomation => _screenAutomation;

  /// The currently running task executor, if any
  TaskExecutor? _currentExecutor;

  /// Execute an action and return the result
  Future<AgentActionResult> execute(
    AgentAction action, {
    AiService? aiService,
    void Function(String)? onProgress,
  }) async {
    try {
      String result;

      switch (action.action) {
        case 'open_app':
          result = await _appLauncher.openApp(
            action.params['app_name'] as String? ?? '',
          );
          break;

        case 'launch_package':
          final packageName = action.params['package_name'] as String? ?? '';
          result = await _appLauncher.openPackage(packageName);
          break;

        case 'make_call':
          result = await _communication.makeCall(
            contactName: action.params['contact_name'] as String?,
            phoneNumber: action.params['phone_number'] as String?,
          );
          break;

        case 'send_sms':
          result = await _communication.sendSms(
            contactName: action.params['contact_name'] as String?,
            phoneNumber: action.params['phone_number'] as String?,
            message: action.params['message'] as String? ?? '',
          );
          break;

        case 'search_contact':
          result = await _contacts.searchAndFormat(
            action.params['query'] as String? ?? '',
          );
          break;

        case 'set_alarm':
          result = await _alarm.setAlarm(
            hour: (action.params['hour'] as num?)?.toInt() ?? 0,
            minute: (action.params['minute'] as num?)?.toInt() ?? 0,
            label: action.params['label'] as String?,
          );
          break;

        case 'set_timer':
          result = await _alarm.setTimer(
            seconds: (action.params['seconds'] as num?)?.toInt() ?? 60,
            label: action.params['label'] as String?,
          );
          break;

        case 'set_volume':
          result = await _systemControl.setVolume(
            (action.params['level'] as num?)?.toInt() ?? 50,
          );
          break;

        case 'set_brightness':
          result = await _systemControl.setBrightness(
            (action.params['level'] as num?)?.toInt() ?? 50,
          );
          break;

        case 'toggle_flashlight':
          result = await _systemControl.toggleFlashlight(
            enable: action.params['enable'] as bool?,
          );
          break;

        case 'set_ringer_mode':
          result = await _systemControl.setRingerMode(
            action.params['mode'] as String? ?? 'normal',
          );
          break;

        case 'media_control':
          result = await _systemControl.mediaControl(
            action.params['action'] as String? ?? 'play_pause',
          );
          break;

        case 'toggle_dnd':
          result = await _systemControl.toggleDnd(
            action.params['enable'] as bool? ?? true,
          );
          break;

        case 'lock_screen':
          result = await _systemControl.lockScreen();
          break;

        case 'open_quick_settings':
          result = await _systemControl.openQuickSettings();
          break;

        case 'open_recents':
          result = await _systemControl.openRecents();
          break;

        case 'open_system_panel':
          result = await _systemControl.openSystemPanel(
            action.params['panel'] as String? ?? 'internet',
          );
          break;

        case 'get_device_status':
        case 'device_diagnostics':
          final base = await _systemControl.getDeviceStatus();
          final voiceLock = await AiraNativeService.isVoiceLockEnabled();
          final incognito = await PrivacyService.isIncognitoMode();
          final eco = await PrivacyService.isEcoBatteryMode();
          result = '$base | Voice Lock: ${voiceLock ? "ON" : "OFF"} | Privacy Incognito: ${incognito ? "ON" : "OFF"} | Eco Mode: ${eco ? "ON" : "OFF"}';
          break;

        case 'speak_briefing':
          final now = DateTime.now();
          final base = await _systemControl.getDeviceStatus();
          final rules = await AutomationService.getRules();
          final activeRules = rules.where((r) => r.enabled).length;
          result = 'Jarvis Briefing (${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}): $base. $activeRules automation rules active.';
          break;

        case 'create_automation':
          final name = action.params['name'] as String? ?? 'Jarvis Automation';
          final trigger = action.params['trigger'] as String? ?? 'manual';
          final filter = action.params['filter'] as String? ?? '';
          final actType = action.params['action_type'] as String? ?? 'toggle_dnd';
          final actParam = action.params['action_param']?.toString() ?? 'true';
          await AutomationService.addRule(
            AutomationRule(
              id: 'auto_${DateTime.now().millisecondsSinceEpoch}',
              name: name,
              trigger: trigger,
              triggerFilter: filter,
              actionType: actType,
              actionParam: actParam,
            ),
          );
          result = 'Automation "$name" created ($trigger → $actType $actParam). Open Automation Studio to manage it.';
          break;

        case 'list_automations':
          final rules = await AutomationService.getRules();
          if (rules.isEmpty) {
            result = 'No automations configured yet.';
          } else {
            result = rules
                .map((r) => '${r.enabled ? "[ON]" : "[OFF]"} ${r.name}: ${r.trigger} → ${r.actionType}')
                .join('\n');
          }
          break;

        case 'generate_image':
          final imgPrompt = action.params['prompt'] as String? ?? action.response;
          final imgStyle = action.params['style'] as String? ?? 'Anime';
          final imgItem = await MediaStudioService.generatePhoto(
            prompt: imgPrompt,
            style: imgStyle,
          );
          result = 'AI Photo "${imgItem.title}" created in Aira Creative Studio! Open Creative Studio to view or share.';
          break;

        case 'generate_video':
          final vidPrompt = action.params['prompt'] as String? ?? action.response;
          final vidStyle = action.params['style'] as String? ?? 'Cinematic';
          final vidItem = await MediaStudioService.generateVideoReel(
            aiService: aiService ?? AiService(),
            prompt: vidPrompt,
            style: vidStyle,
          );
          result = 'AI Video Reel "${vidItem.title}" generated in Aira Creative Studio!';
          break;

        case 'generate_3d_video':
          final v3dPrompt = action.params['prompt'] as String? ?? action.response;
          final v3dItem = await MediaStudioService.generate3DVideo(
            aiService: aiService ?? AiService(),
            prompt: v3dPrompt,
          );
          result = '3D Motion Video "${v3dItem.title}" rendered in Aira Creative Studio!';
          break;

        case 'build_website':
        case 'build_app':
          if (aiService == null) {
            result = 'AI service unavailable for building.';
            break;
          }
          final type = action.action == 'build_website' ? 'website' : 'flutter_app';
          final prompt = action.params['prompt'] as String? ?? action.response;
          onProgress?.call('Building ${type == 'website' ? 'professional website' : 'Flutter app'}...');
          final project = await BuilderService.generateProject(
            aiService: aiService,
            type: type,
            prompt: prompt,
          );
          result = '${type == 'website' ? 'Website' : 'Flutter App'} "${project.title}" built and saved in Aira App & Web Studio! Open Studio to preview or export.';
          break;

        case 'answer_call':
          result = await _systemControl.answerCall();
          break;

        case 'end_call':
          result = await _systemControl.endCall();
          break;

        case 'set_speakerphone':
          result = await _systemControl.setSpeakerphone(
            action.params['on'] as bool? ?? true,
          );
          break;

        case 'run_adb_command':
          result = await _shizuku.runCommand(
            action.params['command'] as String? ?? '',
          );
          break;

        case 'send_email':
          result = await _communication.sendEmail(
            to: action.params['to'] as String? ?? '',
            subject: action.params['subject'] as String?,
            body: action.params['body'] as String?,
          );
          break;

        case 'open_url':
          result = await _appLauncher.openUrl(
            action.params['url'] as String? ?? '',
          );
          break;

        // ─── Screen Automation Actions ────────────────────────

        case 'read_screen':
          result = await _screenAutomation.getScreenDescription();
          break;

        case 'click_element':
          final text = action.params['text'] as String? ?? '';
          final success = await _screenAutomation.clickByText(text);
          result = success ? 'Clicked "$text"' : 'Could not find "$text" to click';
          break;

        case 'type_on_screen':
          final text = action.params['text'] as String? ?? '';
          final hint = action.params['field_hint'] as String?;
          final success = await _screenAutomation.typeText(text, fieldHint: hint);
          result = success ? 'Typed "$text"' : 'Could not type into field';
          break;

        case 'scroll_screen':
          final direction = action.params['direction'] as String? ?? 'down';
          final success = await _screenAutomation.scroll(direction);
          result = success ? 'Scrolled $direction' : 'Could not scroll';
          break;

        case 'press_back':
          final success = await _screenAutomation.pressBack();
          result = success ? 'Pressed back' : 'Could not press back';
          break;

        // ─── Multi-Step Task Execution ────────────────────────

        case 'execute_task':
          final goal = action.params['goal'] as String? ?? action.response;
          if (aiService == null) {
            result = 'AI service not available for task execution.';
            break;
          }
          _currentExecutor = TaskExecutor(
            aiService: aiService,
            screenService: _screenAutomation,
            appLauncher: _appLauncher,
            shizukuService: _shizuku,
            onProgress: onProgress,
          );
          result = await _currentExecutor!.executeTask(goal);
          _currentExecutor = null;
          break;

        default:
          result = action.response;
      }

      return AgentActionResult(
        actionType: action.action,
        success: true,
        details: result,
      );
    } catch (e) {
      return AgentActionResult(
        actionType: action.action,
        success: false,
        details: 'Error: $e',
      );
    }
  }

  /// Cancel the currently running task
  void cancelTask() {
    _currentExecutor?.cancel();
  }
}
