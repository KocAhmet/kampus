import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// Telefonun sensörlerinden adım sayısı ve pusula yönü üretir.
///
/// - Adım: ivmeölçer büyüklüğündeki tepe noktaları sayılır.
/// - Yön: ivmeölçer (yerçekimi) + manyetometre ile eğim düzeltmeli pusula.
///   Telefon elde, ekran yukarı bakacak şekilde, üst kenarı yürüme yönüne
///   bakarak tutulduğunda en iyi sonucu verir.
///
/// GPS kullanılmaz; bu yüzden bina içinde ve internetsiz çalışır.
class MotionService {
  final _stepController = StreamController<int>.broadcast();

  /// Her adımda toplam adım sayısını yayınlar.
  Stream<int> get steps => _stepController.stream;

  int totalSteps = 0;

  /// Derece cinsinden yön (0 = manyetik kuzey, 90 = doğu).
  double heading = 0;
  bool hasHeading = false;

  /// Adım algılama eşiği (m/s²).
  double sensitivity = 1.2;

  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  int _users = 0;

  // Filtre durumları
  double _gx = 0, _gy = 0, _gz = 9.81;
  double _smooth = 9.81, _baseline = 9.81;
  bool _above = false;
  DateTime _lastStep = DateTime.fromMillisecondsSinceEpoch(0);

  double _mx = 0, _my = 0, _mz = 0;
  bool _hasMag = false;
  double _hs = 0, _hc = 1;

  /// Sensörleri başlatır. Birden çok ekran kullanabilir; sayaç tutulur.
  void start() {
    _users++;
    if (_users > 1) return;
    _accSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(_onAcc, onError: (_) {});
    _magSub = magnetometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(_onMag, onError: (_) {});
  }

  void stop() {
    if (_users > 0) _users--;
    if (_users > 0) return;
    _accSub?.cancel();
    _magSub?.cancel();
    _accSub = null;
    _magSub = null;
    hasHeading = false;
    _hasMag = false;
  }

  void _onAcc(AccelerometerEvent e) {
    // Yerçekimi tahmini (yavaş alçak geçiren filtre)
    const g = 0.1;
    _gx += g * (e.x - _gx);
    _gy += g * (e.y - _gy);
    _gz += g * (e.z - _gz);

    // Adım algılama
    final mag = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    _smooth += 0.3 * (mag - _smooth);
    _baseline += 0.02 * (mag - _baseline);
    final dyn = _smooth - _baseline;
    final now = DateTime.now();

    if (!_above && dyn > sensitivity) {
      _above = true;
      if (now.difference(_lastStep).inMilliseconds > 300) {
        _lastStep = now;
        totalSteps++;
        _stepController.add(totalSteps);
      }
    } else if (_above && dyn < sensitivity * 0.3) {
      _above = false;
    }

    _updateHeading();
  }

  void _onMag(MagnetometerEvent e) {
    if (!_hasMag) {
      _mx = e.x;
      _my = e.y;
      _mz = e.z;
      _hasMag = true;
      return;
    }
    const a = 0.2;
    _mx += a * (e.x - _mx);
    _my += a * (e.y - _my);
    _mz += a * (e.z - _mz);
  }

  /// Android'in SensorManager.getRotationMatrix + getOrientation hesabıyla aynı.
  void _updateHeading() {
    if (!_hasMag) return;
    final ax = _gx, ay = _gy, az = _gz;
    final ex = _mx, ey = _my, ez = _mz;

    var hx = ey * az - ez * ay;
    var hy = ez * ax - ex * az;
    var hz = ex * ay - ey * ax;
    final normH = math.sqrt(hx * hx + hy * hy + hz * hz);
    if (normH < 0.1) return; // serbest düşüş / manyetik alan çok zayıf
    hx /= normH;
    hy /= normH;
    hz /= normH;

    final normA = math.sqrt(ax * ax + ay * ay + az * az);
    if (normA < 0.1) return;
    final axn = ax / normA, azn = az / normA;

    final my = azn * hx - axn * hz;
    final azimuth = math.atan2(hy, my); // radyan

    // Dairesel yumuşatma (359° -> 1° geçişinde zıplamasın)
    _hs += 0.15 * (math.sin(azimuth) - _hs);
    _hc += 0.15 * (math.cos(azimuth) - _hc);
    var deg = math.atan2(_hs, _hc) * 180 / math.pi;
    if (deg < 0) deg += 360;
    heading = deg;
    hasHeading = true;
  }
}
