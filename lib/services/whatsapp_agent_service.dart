import 'dart:async';
import 'dart:io';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ai_service.dart';
import 'aira_native_service.dart';

class WhatsAppAgentService {
  final AiService _aiService;
  final FlutterTts _tts = FlutterTts();
  StreamSubscription<Map<String, dynamic>>? _subscription;
  final Map<String, List<String>> _contactMemory = {};
  bool _isBusy = false;

  Function(String sender, String incoming, String reply)? onActivity;

  WhatsAppAgentService(this._aiService);

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('whatsapp_auto_voice_enabled') ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whatsapp_auto_voice_enabled', enabled);
  }

  Future<bool> isIgnoreGroups() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('whatsapp_ignore_groups') ?? true;
  }

  Future<void> setIgnoreGroups(bool ignore) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('whatsapp_ignore_groups', ignore);
  }

  void startListening() {
    _subscription?.cancel();
    _subscription = AiraNativeService.whatsappEvents.listen((event) async {
      if (event['type'] != 'whatsapp_message') return;
      final enabled = await isEnabled();
      if (!enabled) return;

      final isGroup = event['isGroup'] == true;
      if (isGroup && await isIgnoreGroups()) return;

      final sender = (event['sender'] ?? '').toString().trim();
      final message = (event['message'] ?? '').toString().trim();
      final pkg = (event['packageName'] ?? 'com.whatsapp').toString();

      if (sender.isEmpty || message.isEmpty) return;
      if (_isBusy) return;

      _isBusy = true;
      try {
        await _handleIncomingMessage(sender, message, pkg);
      } finally {
        _isBusy = false;
      }
    });
  }

  Future<void> _handleIncomingMessage(
    String sender,
    String message,
    String packageName,
  ) async {
    final history = _contactMemory.putIfAbsent(sender, () => []);
    history.add('$sender: $message');
    if (history.length > 10) {
      history.removeRange(0, history.length - 10);
    }

    final systemPrompt = '''
You are Aira, the owner's personal AI assistant replying to a WhatsApp message on their behalf.
Speak naturally like a helpful, polite human agent talking directly to $sender.
Match the language and tone of $sender (if they write in Hindi/Hinglish, reply in natural Hinglish; if English, reply in English).
Keep your reply short (1 to 2 sentences, max 35 words) because it will be converted to a voice note and sent on WhatsApp.
Do not use markdown, emojis, or formatting. Return only the spoken reply text.
''';

    final prompt = 'Conversation with $sender:\n${history.join('\n')}\n\nReply as Aira:';
    final aiRes = await _aiService.sendTaskMessage(systemPrompt, prompt);
    final replyText = aiRes.content.trim();
    if (replyText.isEmpty) return;

    history.add('Aira: $replyText');

    // Synthesize reply to a WAV file
    await _tts.setLanguage(_looksHindi(replyText) ? 'hi-IN' : 'en-IN');
    await _tts.setSpeechRate(0.5);
    await _tts.setPitch(1.05);

    final dir = await getTemporaryDirectory();
    final fileName = 'aira_wa_${DateTime.now().millisecondsSinceEpoch}.wav';
    final filePath = '${dir.path}/$fileName';

    final synthResult = await _tts.synthesizeToFile(replyText, fileName);
    // flutter_tts may save in app's cache or external files dir depending on Android version;
    // check both filePath and common fallback locations
    String? resolvedPath;
    if (File(filePath).existsSync()) {
      resolvedPath = filePath;
    } else {
      final extDir = await getExternalStorageDirectory();
      if (extDir != null && File('${extDir.path}/$fileName').existsSync()) {
        resolvedPath = '${extDir.path}/$fileName';
      }
    }

    if (synthResult == 1 && resolvedPath != null) {
      await AiraNativeService.shareAudioToWhatsApp(
        filePath: resolvedPath,
        senderName: sender,
        packageName: packageName,
      );
      onActivity?.call(sender, message, replyText);
    }
  }

  bool _looksHindi(String text) {
    final lower = text.toLowerCase();
    const hints = ['hai', 'haan', 'nahi', 'kya', 'kaise', 'aap', 'bhai', 'kar', 'hoon'];
    int hits = 0;
    for (final h in hints) {
      if (RegExp('\\b$h\\b').hasMatch(lower)) hits++;
    }
    return hits >= 2;
  }

  void dispose() {
    _subscription?.cancel();
    _tts.stop();
  }
}