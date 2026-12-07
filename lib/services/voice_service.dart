import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _isInitialized = false;
  bool _isListening = false;

  void Function()? onSpeakStart;
  void Function(String phoneme)? onLipSyncPhoneme;
  void Function()? onSpeakComplete;

  bool get isListening => _isListening;

  Future<void> init() async {
    if (_isInitialized) return;

    _isInitialized = await _speech.initialize(
      onError: (error) {
        _isListening = false;
      },
    );

    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setStartHandler(() {
      onSpeakStart?.call();
    });

    _tts.setProgressHandler((String text, int start, int end, String word) {
      if (word.isEmpty) return;
      onLipSyncPhoneme?.call(_wordToPhoneme(word));
    });

    _tts.setCompletionHandler(() {
      onLipSyncPhoneme?.call('closed');
      onSpeakComplete?.call();
    });

    _tts.setCancelHandler(() {
      onLipSyncPhoneme?.call('closed');
      onSpeakComplete?.call();
    });
  }

  String _wordToPhoneme(String word) {
    final w = word.toLowerCase();
    if (w.contains('o') || w.contains('u')) return 'oh';
    if (w.contains('a')) return 'aa';
    if (w.contains('e') || w.contains('i')) return 'ee';
    return 'aa';
  }

  /// Start listening for speech. Returns transcribed text via callback.
  Future<void> startListening({
    required Function(String) onResult,
    required Function() onDone,
  }) async {
    if (!_isInitialized) await init();
    if (!_isInitialized) return;

    _isListening = true;

    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        if (result.finalResult) {
          _isListening = false;
          onResult(result.recognizedWords);
          onDone();
        }
      },
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.confirmation,
        partialResults: false,
      ),
    );
  }

  /// Stop listening
  Future<void> stopListening() async {
    _isListening = false;
    await _speech.stop();
  }

  /// Speak text aloud
  Future<void> speak(String text) async {
    if (text.isEmpty) return;
    if (!_isInitialized) await init();
    await _tts.speak(text);
  }

  /// Stop speaking
  Future<void> stopSpeaking() async {
    await _tts.stop();
    onLipSyncPhoneme?.call('closed');
    onSpeakComplete?.call();
  }

  void dispose() {
    _speech.stop();
    _tts.stop();
  }
}
