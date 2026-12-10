import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcı ayarları (telefonda kalıcı olarak saklanır).
class SettingsService {
  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Bu telefonu kullanan kişinin ortalama adım uzunluğu (metre).
  double get stepLength => _prefs.getDouble('stepLength') ?? 0.65;
  set stepLength(double v) => _prefs.setDouble('stepLength', v);

  /// Konuşma hızı (Android'de 0.5 normal hızdır).
  double get speechRate => _prefs.getDouble('speechRate') ?? 0.5;
  set speechRate(double v) => _prefs.setDouble('speechRate', v);

  /// Adım algılama eşiği (m/s²). Küçük = daha hassas.
  double get stepSensitivity => _prefs.getDouble('stepSensitivity') ?? 1.2;
  set stepSensitivity(double v) => _prefs.setDouble('stepSensitivity', v);

  /// Her adımda kısa titreşim.
  bool get vibrateOnStep => _prefs.getBool('vibrateOnStep') ?? false;
  set vibrateOnStep(bool v) => _prefs.setBool('vibrateOnStep', v);

  /// En son varılan yer (bir sonraki yolculukta başlangıç olarak önerilir).
  String? get lastNodeId => _prefs.getString('lastNodeId');
  set lastNodeId(String? v) {
    if (v == null) {
      _prefs.remove('lastNodeId');
    } else {
      _prefs.setString('lastNodeId', v);
    }
  }
}
