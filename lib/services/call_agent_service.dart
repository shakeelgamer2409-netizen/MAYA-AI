import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';
import 'aira_native_service.dart';
import 'voice_service.dart';

class CallAgentService {
  final AiService _aiService;
  final VoiceService _voiceService;
  StreamSubscription<Map<String, dynamic>>? _subscription;
  bool _inCallLoop = false;

  Function(String status)? onCallStatus;

  CallAgentService(this._aiService, this._voiceService);

  Future<bool> isAutoAnswerEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('call_auto_answer_enabled') ?? false;
  }

  Future<void> setAutoAnswerEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('call_auto_answer_enabled', enabled);
  }

  Future<String> getGreeting() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('call_greeting_text') ??
        'Hello, I am Aira, personal assistant. How can I help you?';
  }

  Future<void> setGreeting(String greeting) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('call_greeting_text', greeting);
  }

  void startListening() {
    _subscription?.cancel();
    _subscription = AiraNativeService.callEvents.listen((event) async {
      final type = event['type']?.toString() ?? '';
      if (type == 'incoming_call') {
        final enabled = await isAutoAnswerEnabled();
        if (!enabled) return;

        final number = (event['phoneNumber'] ?? 'Unknown').toString();
        onCallStatus?.call('Incoming call from $number, answering...');

        await Future.delayed(const Duration(seconds: 2));
        final res = await AiraNativeService.answerIncomingCall();
        if (res['success'] == true) {
          await AiraNativeService.setSpeakerphone(true);
          onCallStatus?.call('Call answered ($number). Aira is talking...');
          _runCallLoop(number);
        } else {
          onCallStatus?.call('Could not auto-answer: ${res['error'] ?? 'unknown'}');
        }
      } else if (type == 'call_ended') {
        _inCallLoop = false;
        await _voiceService.stopListening();
        await _voiceService.stopSpeaking();
        onCallStatus?.call('Call ended.');
      }
    });
  }

  Future<void> _runCallLoop(String caller) async {
    if (_inCallLoop) return;
    _inCallLoop = true;

    final greeting = await getGreeting();
    await _voiceService.speak(greeting);

    final history = <String>['Aira: $greeting'];

    // Run up to 6 conversational turns while call is active
    for (int turn = 0; turn < 6 && _inCallLoop; turn++) {
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!_inCallLoop) break;

      final completer = Completer<String>();
      await _voiceService.startListening(
        onResult: (text) {
          if (!completer.isCompleted) completer.complete(text);
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete('');
        },
      );

      final heard = await completer.future.timeout(
        const Duration(seconds: 8),
        onTimeout: () => '',
      );

      if (!_inCallLoop) break;
      if (heard.trim().isEmpty) continue;

      history.add('Caller: $heard');
      onCallStatus?.call('Caller ($caller): $heard');

      final systemPrompt = '''
You are Aira, an AI phone assistant speaking on a live phone call on behalf of the phone owner.
Keep your answers natural, polite, and very brief (1 to 2 sentences) so the caller can easily hear and respond.
Match the caller's language (English or Hinglish).
''';
      final aiRes = await _aiService.sendTaskMessage(
        systemPrompt,
        'Call with $caller:\n${history.join('\n')}\n\nReply as Aira:',
      );
      final reply = aiRes.content.trim();
      if (reply.isNotEmpty && _inCallLoop) {
        history.add('Aira: $reply');
        onCallStatus?.call('Aira: $reply');
        await _voiceService.speak(reply);
      }
    }
  }

  void dispose() {
    _inCallLoop = false;
    _subscription?.cancel();
  }
}