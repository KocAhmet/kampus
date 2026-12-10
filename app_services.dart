import 'services/map_repository.dart';
import 'services/motion_service.dart';
import 'services/settings_service.dart';
import 'services/speech_service.dart';
import 'services/tts_service.dart';

/// Uygulama genelinde kullanılan servisler (tek örnek).
class AppServices {
  AppServices._();
  static final AppServices instance = AppServices._();

  final settings = SettingsService();
  final tts = TtsService();
  final speech = SpeechService();
  final motion = MotionService();
  final maps = MapRepository();

  Future<void> init() async {
    await settings.init();
    await tts.init(settings.speechRate);
    motion.sensitivity = settings.stepSensitivity;
    await maps.load();
  }
}

final services = AppServices.instance;
