import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../models/campus_map.dart';
import '../utils/text_utils.dart';
import 'route_planner.dart';

/// Rota boyunca önünden geçilecek isimli nokta (ör. derslik kapısı).
class Checkpoint {
  final MapNode node;
  final double atMeters; // segment başından itibaren
  bool announced = false;
  Checkpoint(this.node, this.atMeters);
}

/// Aynı yöne giden ardışık rota parçalarının birleşimi = tek bir "düz yürü" talimatı.
class Segment {
  double heading;
  double meters;
  final MapNode start;
  MapNode end;
  final List<Checkpoint> checkpoints = [];
  Segment(this.start, this.end, this.meters, this.heading);
}

enum GuidancePhase { orienting, walking, arrived }

/// Sesli yönlendirmenin beyni.
///
/// Akış: her segmentte önce doğru yöne dön (pusula ile kontrol edilir),
/// sonra adım sayarak yürü. Yol üzerindeki derslik kapıları sesli okunur.
/// Kullanıcı "Buradayım" diyerek adım sayısındaki hatayı düzeltebilir.
class GuidanceController extends ChangeNotifier {
  final MapNode start;
  final MapNode destination;
  final List<Segment> segments;

  int index = 0;
  int stepsInSegment = 0;
  GuidancePhase phase = GuidancePhase.orienting;
  String instruction = '';

  StreamSubscription<int>? _stepSub;
  Timer? _ticker;
  int? _lastTotal;
  DateTime? _alignedSince;
  DateTime _lastOrientPrompt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastDriftWarn = DateTime.fromMillisecondsSinceEpoch(0);
  int _driftSteps = 0;
  bool _disposed = false;
  bool _started = false;

  GuidanceController({
    required this.start,
    required this.destination,
    required List<RouteLeg> legs,
  }) : segments = buildSegments(legs);

  // ---------------------------------------------------------------- yardımcılar

  double get _stepLength => services.settings.stepLength;
  Segment get current => segments[index];
  int get targetSteps => math.max(1, (current.meters / _stepLength).round());
  int get remainingSteps => math.max(0, targetSteps - stepsInSegment);
  double get totalMeters => segments.fold(0.0, (s, e) => s + e.meters);

  /// Pusulaya göre şu an hedef yönden ne kadar saptığı (sağ +, sol -).
  double? get headingError {
    final m = services.motion;
    if (!m.hasHeading || phase == GuidancePhase.arrived) return null;
    return headingDelta(current.heading, m.heading);
  }

  static List<Segment> buildSegments(List<RouteLeg> legs) {
    final result = <Segment>[];
    for (final leg in legs) {
      final last = result.isEmpty ? null : result.last;
      if (last != null && headingDelta(leg.heading, last.heading).abs() < 25) {
        // Aynı yöne devam: segmenti uzat, aradaki noktayı "önünden geçilen" yap
        if (!last.end.isWaypoint) {
          last.checkpoints.add(Checkpoint(last.end, last.meters));
        }
        final total = last.meters + leg.meters;
        last.heading = circularMean([last.heading, leg.heading]);
        last.meters = total;
        last.end = leg.to;
      } else {
        result.add(Segment(leg.from, leg.to, leg.meters, leg.heading));
      }
    }
    return result;
  }

  void _say(String text) {
    instruction = text;
    services.tts.say(text);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _stepsText(int n) => n <= 1 ? '1 adım' : '$n adım';

  String _walkText() =>
      'Bu yönde yaklaşık ${_stepsText(remainingSteps)} düz yürü.';

  // ---------------------------------------------------------------- yaşam döngüsü

  void begin() {
    services.motion.start();
    _stepSub = services.motion.steps.listen(_onStep);
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());

    if (segments.isEmpty) {
      phase = GuidancePhase.arrived;
      _say('Zaten ${destination.name} konumundasın.');
      return;
    }
    final meters = totalMeters.round();
    // Sensörlerin oturması için kısa bir bekleme
    Future.delayed(const Duration(milliseconds: 800), () {
      if (_disposed) return;
      _beginSegment(prefix: '${destination.name} için rota hazır. Toplam yaklaşık $meters metre. ');
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _stepSub?.cancel();
    _ticker?.cancel();
    services.motion.stop();
    services.tts.stop();
    super.dispose();
  }

  // ---------------------------------------------------------------- akış

  void _beginSegment({String prefix = '', String? turn}) {
    _started = true;
    stepsInSegment = 0;
    _alignedSince = null;
    _driftSteps = 0;
    final m = services.motion;

    if (!m.hasHeading) {
      // Pusula yoksa sadece adım sayarak devam et
      phase = GuidancePhase.walking;
      _say('$prefix${turn != null ? '$turn. ' : ''}${_walkText()}');
      return;
    }

    final delta = headingDelta(current.heading, m.heading);
    if (delta.abs() < 25) {
      phase = GuidancePhase.walking;
      _say('$prefix${_walkText()}');
    } else {
      phase = GuidancePhase.orienting;
      _lastOrientPrompt = DateTime.now();
      final t = turn ?? turnPhrase(delta);
      _say('$prefix$t. Yönün doğru olunca haber vereceğim.');
    }
  }

  void _tick() {
    if (_disposed) return;
    final err = headingError;

    if (_started && phase == GuidancePhase.orienting && err != null) {
      final now = DateTime.now();
      if (err.abs() < 20) {
        _alignedSince ??= now;
        if (now.difference(_alignedSince!).inMilliseconds > 700) {
          phase = GuidancePhase.walking;
          HapticFeedback.mediumImpact();
          _say('Tamam. ${_walkText()}');
        }
      } else {
        _alignedSince = null;
        if (now.difference(_lastOrientPrompt).inSeconds >= 4) {
          _lastOrientPrompt = now;
          final side = err > 0 ? 'sağa' : 'sola';
          _say(err.abs() > 90 ? turnPhrase(err) : 'Biraz daha $side');
        }
      }
    }
    _notify(); // ekrandaki yön göstergesi güncellensin
  }

  void _onStep(int total) {
    final diff = _lastTotal == null ? 1 : total - _lastTotal!;
    _lastTotal = total;
    if (phase != GuidancePhase.walking || diff <= 0) return;

    stepsInSegment += diff;
    if (services.settings.vibrateOnStep) HapticFeedback.selectionClick();

    // Önünden geçilen noktalar
    for (final cp in current.checkpoints) {
      if (cp.announced) continue;
      final at = (cp.atMeters / _stepLength).round();
      if (stepsInSegment >= at) {
        cp.announced = true;
        HapticFeedback.lightImpact();
        _say('${cp.node.name} önündesin.');
        return;
      }
    }

    // Varış
    if (stepsInSegment >= targetSteps) {
      _completeSegment();
      return;
    }

    // Kalan adım bildirimi
    final rem = remainingSteps;
    if (rem == 5 || (rem > 5 && rem % 10 == 0 && targetSteps > 15)) {
      _say('${_stepsText(rem)} kaldı.');
      return;
    }

    // Yoldan sapma uyarısı
    final err = headingError;
    if (err != null && err.abs() > 35) {
      _driftSteps++;
      final now = DateTime.now();
      if (_driftSteps >= 3 && now.difference(_lastDriftWarn).inSeconds >= 4) {
        _lastDriftWarn = now;
        _driftSteps = 0;
        _say(err > 0 ? 'Biraz sağa yönel.' : 'Biraz sola yönel.');
      }
    } else {
      _driftSteps = 0;
    }
  }

  void _completeSegment() {
    final seg = current;
    services.settings.lastNodeId = seg.end.id;

    if (index >= segments.length - 1) {
      phase = GuidancePhase.arrived;
      HapticFeedback.heavyImpact();
      final hint = destination.hint.isNotEmpty ? ' ${destination.hint}' : '';
      _say('Hedefe ulaştın: ${destination.name}.$hint');
      return;
    }

    final prevHeading = seg.heading;
    index++;
    final turn = turnPhrase(headingDelta(current.heading, prevHeading));
    final here = seg.end.isWaypoint ? '' : '${seg.end.name} noktasına geldin. ';
    final hint = (!seg.end.isWaypoint && seg.end.hint.isNotEmpty) ? '${seg.end.hint}. ' : '';
    HapticFeedback.mediumImpact();
    _beginSegment(prefix: '$here$hint', turn: turn);
  }

  // ---------------------------------------------------------------- kullanıcı düğmeleri

  /// Talimatı tekrar söyler (kalan adım sayısıyla güncel olarak).
  void repeat() {
    switch (phase) {
      case GuidancePhase.arrived:
        _say('Hedefe ulaştın: ${destination.name}.');
        break;
      case GuidancePhase.orienting:
        final err = headingError;
        _say(err == null ? instruction : '${turnPhrase(err)}. Yönün doğru olunca haber vereceğim.');
        break;
      case GuidancePhase.walking:
        final target = current.end.isWaypoint ? 'Sonraki dönüşe' : '${current.end.name} noktasına';
        _say('$target yaklaşık ${_stepsText(remainingSteps)} kaldı.');
        break;
    }
  }

  /// "Buradayım": kullanıcı segmentin sonuna vardığını söylüyor (adım hatası düzeltilir).
  void confirmHere() {
    if (phase == GuidancePhase.arrived) return;
    _completeSegment();
  }
}
