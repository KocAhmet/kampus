import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Kullanıcının söylediğini metne çevirir (Türkçe).
class SpeechService {
  final SpeechToText _stt = SpeechToText();
  bool _initialized = false;
  bool _available = false;
  String? _localeId;

  Completer<String?>? _pending;
  String _lastWords = '';

  bool get isListening => _stt.isListening;

  Future<bool> _ensureInit() async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      _available = await _stt.initialize(
        onError: _onError,
        onStatus: _onStatus,
      );
      if (_available) {
        final locales = await _stt.locales();
        for (final l in locales) {
          if (l.localeId.toLowerCase().startsWith('tr')) {
            _localeId = l.localeId;
            break;
          }
        }
        _localeId ??= 'tr_TR';
      }
    } catch (_) {
      _available = false;
    }
    return _available;
  }

  void _onError(SpeechRecognitionError e) {
    _finish();
  }

  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      // Son sonuç gelmesi için çok kısa bekle
      Future.delayed(const Duration(milliseconds: 400), _finish);
    }
  }

  void _finish() {
    final p = _pending;
    if (p != null && !p.isCompleted) {
      final w = _lastWords.trim();
      p.complete(w.isEmpty ? null : w);
    }
  }

  /// Bir kez dinler; anlaşılan metni ya da hiçbir şey anlaşılmadıysa null döner.
  Future<String?> listenOnce({Duration timeout = const Duration(seconds: 8)}) async {
    if (!await _ensureInit()) return null;
    if (_stt.isListening) await _stt.stop();

    _lastWords = '';
    final completer = Completer<String?>();
    _pending = completer;

    await _stt.listen(
      localeId: _localeId,
      listenFor: timeout,
      pauseFor: const Duration(seconds: 3),
      onResult: (SpeechRecognitionResult r) {
        _lastWords = r.recognizedWords;
        if (r.finalResult) _finish();
      },
    );

    // Güvenlik: ne olursa olsun belirli sürede bitsin
    Timer(timeout + const Duration(seconds: 2), () async {
      if (!completer.isCompleted) {
        await _stt.stop();
        _finish();
      }
    });

    return completer.future;
  }

  Future<void> stop() async {
    if (!_initialized || !_available) return;
    await _stt.stop();
    _finish();
  }
}
