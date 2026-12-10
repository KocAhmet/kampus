import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/campus_map.dart';
import '../services/guidance_controller.dart';
import '../services/route_planner.dart';
import '../widgets/big_button.dart';

/// Sesli yönlendirme ekranı.
/// Üstte büyük "Tekrarla", ortada "Buradayım", altta "Bitir" düğmesi var.
class GuidanceScreen extends StatefulWidget {
  final MapNode start;
  final MapNode destination;
  final List<RouteLeg> legs;

  const GuidanceScreen({
    super.key,
    required this.start,
    required this.destination,
    required this.legs,
  });

  @override
  State<GuidanceScreen> createState() => _GuidanceScreenState();
}

class _GuidanceScreenState extends State<GuidanceScreen> {
  late final GuidanceController _c;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _c = GuidanceController(
      start: widget.start,
      destination: widget.destination,
      legs: widget.legs,
    )..addListener(_refresh);
    _c.begin();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _c.removeListener(_refresh);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final arrived = _c.phase == GuidancePhase.arrived;
    final err = _c.headingError;
    final segCount = _c.segments.length;

    return Scaffold(
      appBar: AppBar(title: Text('→ ${widget.destination.name}')),
      body: SafeArea(
        child: Column(
          children: [
            // Görenler / test eden için durum bilgisi (TalkBack de okur)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _c.instruction,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, color: Colors.white),
                ),
              ),
            ),
            if (!arrived && segCount > 0)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Text('Bölüm ${_c.index + 1}/$segCount',
                      style: const TextStyle(fontSize: 18, color: Colors.white70)),
                  Text('Kalan: ${_c.remainingSteps} adım',
                      style: const TextStyle(fontSize: 18, color: Colors.white70)),
                  if (err != null)
                    ExcludeSemantics(
                      child: Transform.rotate(
                        angle: err * math.pi / 180,
                        child: Icon(
                          Icons.navigation,
                          size: 40,
                          color: err.abs() < 20 ? Colors.greenAccent : Colors.orangeAccent,
                        ),
                      ),
                    ),
                ],
              ),
            Expanded(
              flex: 3,
              child: BigButton(
                label: 'Tekrarla',
                hint: 'Son talimatı yeniden söyler',
                icon: Icons.replay,
                expand: true,
                onPressed: _c.repeat,
              ),
            ),
            Expanded(
              flex: 3,
              child: BigButton(
                label: arrived ? 'Vardın' : 'Buradayım\n(sonraki adım)',
                hint: 'Bu bölümün sonuna vardıysan dokun; adım sayısındaki hata düzeltilir',
                icon: Icons.flag,
                expand: true,
                background: const Color(0xFF81C784),
                onPressed: arrived ? null : _c.confirmHere,
              ),
            ),
            Expanded(
              flex: 1,
              child: BigButton(
                label: arrived ? 'Ana ekrana dön' : 'Yönlendirmeyi bitir',
                expand: true,
                background: const Color(0xFFE57373),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
