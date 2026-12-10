import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _isInitialized = false;
  bool _isListening = false;
  String? _selectedLocaleId;

  Function()? _onDone;
  Function(String)? _onError;

  void Function()? onSpeakStart;
  void Function(String phoneme)? onLipSyncPhoneme;
  void Function()? onSpeakComplete;

  bool get isListening => _isListening;

  Future<bool> ensureMicrophonePermission() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      status = await Permission.microphone.request();
    }
    return status.isGranted;
  }

  Future<bool> init({bool forceReinit = false}) async {
    if (_isInitialized && !forceReinit) return true;

    _isInitialized = await _speech.initialize(
      onError: (error) {
        _isListening = false;
        _onError?.call(error.errorMsg);
        _onDone?.call();
      },
      onStatus: (status) {
        if (status == 'listening') {
          _isListening = true;
        } else if (status == 'done' || status == 'notListening') {
          if (_isListening) {
            _isListening = false;
            _onDone?.call();
          }
        }
      },
    );

    if (_isInitialized) {
      try {
        final locales = await _speech.locales();
        for (final preferred in ['en_IN', 'hi_IN', 'en_US']) {
          final match = locales.where(
            (l) => l.localeId.toLowerCase() == preferred.toLowerCase(),
          );
          if (match.isNotEmpty) {
            _selectedLocaleId = match.first.localeId;
            break;
          }
        }
      } catch (_) {}
    }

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

    return _isInitialized;
  }

  String _wordToPhoneme(String word) {
    final w = word.toLowerCase();
    if (w.contains('o') || w.contains('u')) return 'oh';
    if (w.contains('a')) return 'aa';
    if (w.contains('e') || w.contains('i')) return 'ee';
    return 'aa';
  }

  /// Start listening for speech. Returns transcribed text via callback.
  Future<bool> startListening({
    required Function(String) onResult,
    required Function() onDone,
    Function(String)? onPartialResult,
    Function(String)? onError,
    Function(double)? onSoundLevel,
  }) async {
    final hasPermission = await ensureMicrophonePermission();
    if (!hasPermission) {
      onError?.call('Microphone permission denied');
      onDone();
      return false;
    }

    await stopSpeaking();
    if (_speech.isListening) {
      await _speech.stop();
    }

    if (!_isInitialized) {
      await init(forceReinit: true);
    }
    if (!_isInitialized) {
      onError?.call('Speech recognition unavailable on this device');
      onDone();
      return false;
    }

    _onDone = onDone;
    _onError = onError;
    _isListening = true;

    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        final words = result.recognizedWords.trim();
        if (!result.finalResult) {
          if (words.isNotEmpty) {
            onPartialResult?.call(words);
          }
          return;
        }
        _isListening = false;
        if (words.isNotEmpty) {
          onResult(words);
        } else {
          onError?.call('No speech detected');
        }
        onDone();
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      localeId: _selectedLocaleId,
      onSoundLevelChange: onSoundLevel != null ? (level) => onSoundLevel(level) : null,
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
      ),
    );
    return true;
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
