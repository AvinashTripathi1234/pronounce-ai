import 'dart:developer' as dev;
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/phoneme_feedback.dart';
import 'phonetic_scorer.dart';

enum SpeechSessionStatus {
  idle,
  initializing,
  listening,
  evaluated,
  error,
}

/// Standalone on-device speech recognition & pronunciation evaluation service.
/// Uses the Android device's built-in SpeechRecognizer — zero backend server needed.
class OnDeviceSpeechService extends ChangeNotifier {
  final SpeechToText _speech = SpeechToText();

  bool _isInitialized = false;
  SpeechSessionStatus _status = SpeechSessionStatus.idle;
  SpeechSessionStatus get status => _status;

  bool get isListening => _status == SpeechSessionStatus.listening;

  String _liveTranscript = '';
  String get liveTranscript => _liveTranscript;

  double _soundLevel = 0.0; // Normalized 0.0..1.0 for waveform visualizer
  double get soundLevel => _soundLevel;

  double _lastConfidence = -1.0;
  String _activeTargetSentence = '';
  DateTime? _sessionStartTime;
  DateTime? _firstSpeechTime;

  PronunciationFeedback _currentFeedback = PronunciationFeedback.empty();
  PronunciationFeedback get currentFeedback => _currentFeedback;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  int _completedAttempts = 0;
  int get completedAttempts => _completedAttempts;

  double _bestScore = 0.0;
  double get bestScore => _bestScore;

  List<String> _availableLocaleIds = [];
  String? _lastAttemptedLocaleId;
  bool _retriedWithDefaultLocale = false;
  bool _forceDefaultLocale = false;
  bool _isRetrying = false;
  String _activeAccent = '🇺🇸 General American';

  Future<bool> _ensureInitialized() async {
    final perm = await Permission.microphone.request();
    if (!perm.isGranted) {
      _setError(
        perm.isPermanentlyDenied
            ? 'Microphone permission is blocked. Enable it in Android App Settings.'
            : 'Microphone permission is required to hear your pronunciation.',
      );
      return false;
    }

    if (_isInitialized) return true;

    _status = SpeechSessionStatus.initializing;
    _errorMessage = null;
    notifyListeners();

    try {
      final ok = await _speech.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
      );
      if (!ok) {
        _setError(
          'Speech recognition is unavailable on this device. Make sure Google Speech Services is enabled.',
        );
        return false;
      }
      _isInitialized = true;
      try {
        final locales = await _speech.locales();
        _availableLocaleIds = locales.map((l) => l.localeId).toList();
      } catch (_) {
        _availableLocaleIds = [];
      }
      return true;
    } catch (e) {
      dev.log('Speech init failed: $e', name: 'OnDeviceSpeechService');
      _setError('Could not start microphone: $e');
      return false;
    }
  }

  String? _resolveLocaleId(String accentLabel) {
    // If a previous explicit locale failed on this device, stay on system default.
    if (_forceDefaultLocale) return null;

    // If Android returned no locale list, let the OS choose its own active default locale
    // instead of forcing en_US (which causes error_language_unavailable on many phones).
    if (_availableLocaleIds.isEmpty) return null;

    String preferred = 'en_US';
    if (accentLabel.contains('British') || accentLabel.contains('GB')) {
      preferred = 'en_GB';
    } else if (accentLabel.contains('Australian') || accentLabel.contains('AU')) {
      preferred = 'en_AU';
    } else if (accentLabel.contains('Canadian')) {
      preferred = 'en_CA';
    }

    if (_availableLocaleIds.contains(preferred)) return preferred;

    final dashed = preferred.replaceAll('_', '-');
    if (_availableLocaleIds.contains(dashed)) return dashed;

    // Fallback to any English locale installed on the phone (e.g. en_IN)
    for (final id in _availableLocaleIds) {
      if (id.toLowerCase().startsWith('en')) return id;
    }
    return null;
  }

  Future<bool> startListening({
    required String targetSentence,
    String accent = '🇺🇸 General American',
  }) async {
    final ready = await _ensureInitialized();
    if (!ready) return false;

    _activeTargetSentence = targetSentence;
    _activeAccent = accent;
    _liveTranscript = '';
    _lastConfidence = -1.0;
    _soundLevel = 0.0;
    _errorMessage = null;
    _firstSpeechTime = null;
    _sessionStartTime = DateTime.now();
    _currentFeedback = PronunciationFeedback.empty();
    _retriedWithDefaultLocale = false;
    _status = SpeechSessionStatus.listening;
    notifyListeners();

    final localeId = _resolveLocaleId(accent);
    return _beginListen(localeId);
  }

  Future<bool> _beginListen(String? localeId) async {
    try {
      _lastAttemptedLocaleId = localeId;
      _isRetrying = false;
      await _speech.listen(
        onResult: _handleResult,
        onSoundLevelChange: _handleSoundLevel,
        localeId: localeId,
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          onDevice: false,
        ),
      );
      return true;
    } catch (e) {
      dev.log('Speech listen failed: $e', name: 'OnDeviceSpeechService');
      if (localeId != null && !_retriedWithDefaultLocale) {
        _retriedWithDefaultLocale = true;
        _forceDefaultLocale = true;
        return _beginListen(null);
      }
      _setError('Could not start listening: $e');
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      await _speech.stop();
    } catch (e) {
      dev.log('Speech stop error: $e', name: 'OnDeviceSpeechService');
    }
    _soundLevel = 0.0;
    if (_liveTranscript.trim().isNotEmpty) {
      _finalizeEvaluation();
    } else if (_status == SpeechSessionStatus.listening) {
      _status = SpeechSessionStatus.idle;
      notifyListeners();
    }
  }

  void clearSession() {
    if (_speech.isListening) {
      _speech.stop();
    }
    _liveTranscript = '';
    _soundLevel = 0.0;
    _errorMessage = null;
    _currentFeedback = PronunciationFeedback.empty();
    _status = SpeechSessionStatus.idle;
    notifyListeners();
  }

  void _handleResult(SpeechRecognitionResult result) {
    final text = result.recognizedWords.trim();
    if (text.isNotEmpty && _firstSpeechTime == null) {
      _firstSpeechTime = DateTime.now();
    }
    _liveTranscript = text;
    if (result.hasConfidenceRating && result.confidence >= 0.0) {
      _lastConfidence = result.confidence;
    }

    if (text.isNotEmpty) {
      final elapsed = _firstSpeechTime != null
          ? DateTime.now().difference(_firstSpeechTime!)
          : (_sessionStartTime != null ? DateTime.now().difference(_sessionStartTime!) : null);

      _currentFeedback = PhoneticScorer.evaluate(
        targetSentence: _activeTargetSentence,
        spokenTranscript: text,
        confidence: _lastConfidence,
        duration: elapsed,
        isFinal: result.finalResult,
      );
    }

    if (result.finalResult) {
      _soundLevel = 0.0;
      if (text.isNotEmpty) {
        _finalizeEvaluation();
      } else {
        _setError("Didn't catch any words. Tap the mic and speak clearly.");
      }
    } else {
      notifyListeners();
    }
  }

  void _finalizeEvaluation() {
    final elapsed = _firstSpeechTime != null
        ? DateTime.now().difference(_firstSpeechTime!)
        : (_sessionStartTime != null ? DateTime.now().difference(_sessionStartTime!) : null);

    _currentFeedback = PhoneticScorer.evaluate(
      targetSentence: _activeTargetSentence,
      spokenTranscript: _liveTranscript,
      confidence: _lastConfidence,
      duration: elapsed,
      isFinal: true,
    );

    _completedAttempts++;
    if (_currentFeedback.overallScore > _bestScore) {
      _bestScore = _currentFeedback.overallScore;
    }
    _soundLevel = 0.0;
    _status = SpeechSessionStatus.evaluated;
    _errorMessage = null;
    notifyListeners();
  }

  void _handleSoundLevel(double level) {
    // Android typically reports dB values roughly between -2 and 10
    final normalized = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
    if ((normalized - _soundLevel).abs() > 0.04) {
      _soundLevel = normalized;
      notifyListeners();
    }
  }

  void _handleStatus(String statusStr) {
    dev.log('Speech status: $statusStr', name: 'OnDeviceSpeechService');
    if (statusStr == 'notListening' || statusStr == 'done') {
      _soundLevel = 0.0;
      if (_isRetrying) return;
      if (_status == SpeechSessionStatus.listening) {
        if (_liveTranscript.trim().isNotEmpty) {
          _finalizeEvaluation();
        } else {
          _status = SpeechSessionStatus.idle;
          notifyListeners();
        }
      }
    }
  }

  void _handleError(SpeechRecognitionError error) {
    dev.log('Speech error: ${error.errorMsg} (permanent: ${error.permanent})', name: 'OnDeviceSpeechService');
    _soundLevel = 0.0;

    if (_liveTranscript.trim().isNotEmpty) {
      _finalizeEvaluation();
      return;
    }

    final code = error.errorMsg.toLowerCase();
    if ((code.contains('language_unavailable') || code.contains('language_not_supported')) &&
        _lastAttemptedLocaleId != null &&
        !_retriedWithDefaultLocale) {
      // Automatically retry with device's default speech locale
      _retriedWithDefaultLocale = true;
      _forceDefaultLocale = true;
      _isRetrying = true;
      _errorMessage = null;
      _status = SpeechSessionStatus.listening;
      notifyListeners();
      dev.log(
        'Locale $_lastAttemptedLocaleId unavailable on $_activeAccent; retrying with device default.',
        name: 'OnDeviceSpeechService',
      );
      Future.delayed(const Duration(milliseconds: 250), () {
        if (_isRetrying && _status == SpeechSessionStatus.listening) {
          _beginListen(null);
        }
      });
      return;
    }

    if (code.contains('language_unavailable') || code.contains('language_not_supported')) {
      _setError(
        'Speech language pack not available on this phone. Open Settings → General Management → Voice input (or Google Speech Services) and enable English.',
      );
    } else if (code.contains('no_match') || code.contains('speech_timeout')) {
      _setError("Didn't catch that — tap the mic and speak a little closer.");
    } else if (code.contains('permission')) {
      _setError('Microphone permission denied. Enable it in Android Settings.');
    } else if (code.contains('network')) {
      _setError('Speech service needs internet or an offline English pack in Android Settings.');
    } else {
      _setError('Speech recognizer issue: ${error.errorMsg}');
    }
  }

  void _setError(String message) {
    _errorMessage = message;
    _soundLevel = 0.0;
    _status = SpeechSessionStatus.error;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_speech.isListening) {
      _speech.stop();
    }
    super.dispose();
  }
}
