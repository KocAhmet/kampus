import 'dart:async';

import 'package:flutter/material.dart';

import '../app_services.dart';

/// Ayarlar + adım uzunluğu kalibrasyonu.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _distance = TextEditingController(text: '10');
  StreamSubscription<int>? _sub;
  bool _calibrating = false;
  int _calSteps = 0;
  int? _lastTotal;

  @override
  void initState() {
    super.initState();
    services.motion.start();
    _sub = services.motion.steps.listen((total) {
      final diff = _lastTotal == null ? 1 : total - _lastTotal!;
      _lastTotal = total;
      if (diff > 0 && mounted) {
        setState(() {
          if (_calibrating) _calSteps += diff;
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    services.motion.stop();
    _distance.dispose();
    super.dispose();
  }

  void _toggleCalibration() {
    if (!_calibrating) {
      setState(() {
        _calibrating = true;
        _calSteps = 0;
      });
      services.tts.say('Ölçüm başladı. Belirlediğin mesafeyi normal hızında yürü, sonra bitir düğmesine dokun.');
      return;
    }
    final meters = double.tryParse(_distance.text.replaceAll(',', '.')) ?? 0;
    setState(() => _calibrating = false);
    if (_calSteps < 5 || meters <= 0) {
      services.tts.say('Ölçüm için yeterli adım algılanmadı.');
      return;
    }
    final len = (meters / _calSteps).clamp(0.3, 1.2).toDouble();
    services.settings.stepLength = len;
    setState(() {});
    services.tts.say('$_calSteps adım. Adım uzunluğun ${(len * 100).round()} santimetre olarak kaydedildi.');
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFFFFD600))),
      );

  @override
  Widget build(BuildContext context) {
    final s = services.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        children: [
          _section('Adım uzunluğu: ${(s.stepLength * 100).round()} cm'),
          Slider(
            value: s.stepLength.clamp(0.3, 1.2).toDouble(),
            min: 0.3,
            max: 1.2,
            divisions: 90,
            label: '${(s.stepLength * 100).round()} cm',
            onChanged: (v) => setState(() => s.stepLength = v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _distance,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Ölçüm mesafesi (metre)'),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _toggleCalibration,
                  child: Text(_calibrating ? 'Bitir ($_calSteps adım)' : 'Yürüyerek ölç'),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Not: Haritayı kaydeden kişi ve uygulamayı kullanan kişi kendi telefonlarında '
              'adım uzunluğunu ölçmeli. Harita metre olarak saklandığı için farklı adım '
              'uzunlukları sorun olmaz.',
              style: TextStyle(fontSize: 16, color: Colors.white70),
            ),
          ),
          _section('Konuşma hızı'),
          Slider(
            value: s.speechRate.clamp(0.2, 0.9).toDouble(),
            min: 0.2,
            max: 0.9,
            divisions: 14,
            label: s.speechRate.toStringAsFixed(2),
            onChanged: (v) => setState(() => s.speechRate = v),
            onChangeEnd: (v) async {
              await services.tts.setRate(v);
              services.tts.say('Konuşma hızı bu kadar.');
            },
          ),
          _section('Adım algılama hassasiyeti'),
          Slider(
            value: s.stepSensitivity.clamp(0.5, 3.0).toDouble(),
            min: 0.5,
            max: 3.0,
            divisions: 25,
            label: s.stepSensitivity.toStringAsFixed(1),
            onChanged: (v) => setState(() {
              s.stepSensitivity = v;
              services.motion.sensitivity = v;
            }),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Sola = daha hassas (fazla adım sayıyorsa sağa çek). '
              'Sensör toplam adım: ${services.motion.totalSteps}',
              style: const TextStyle(fontSize: 16, color: Colors.white70),
            ),
          ),
          SwitchListTile(
            title: const Text('Her adımda titreşim'),
            value: s.vibrateOnStep,
            onChanged: (v) => setState(() => s.vibrateOnStep = v),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
