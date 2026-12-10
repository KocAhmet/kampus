import 'package:flutter_tts/flutter_tts.dart';

/// Metni Türkçe sesli okur.
class TtsService {
  final FlutterTts _tts = FlutterTts();

  Future<void> init(double rate) async {
    try {
      await _tts.setLanguage('tr-TR');
      await _tts.setSpeechRate(rate);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      // speak() konuşma bitince tamamlansın (mikrofonu konuşma bitince açabilmek için)
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      // Bazı cihazlarda TTS motoru yoksa uygulama yine de açılsın
    }
  }

  Future<void> setRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  /// [interrupt] true ise o anki konuşmayı kesip yenisini söyler.
  Future<void> say(String text, {bool interrupt = true}) async {
    if (text.trim().isEmpty) return;
    try {
      if (interrupt) await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}
