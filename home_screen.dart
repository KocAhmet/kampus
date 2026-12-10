import 'package:flutter/material.dart';

import '../app_services.dart';
import '../services/route_planner.dart';
import '../widgets/big_button.dart';
import 'guidance_screen.dart';
import 'map_manage_screen.dart';
import 'place_picker_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      services.tts.say('Kampüs Rehberi. Bir yere gitmek için ekranın üst yarısındaki düğmeye dokun.');
    });
  }

  Future<void> _go() async {
    final map = services.maps.map;
    if (map.namedPlaces.length < 2) {
      services.tts.say('Haritada yeterli yer yok. Önce kayıt modunda yer ekleyin.');
      return;
    }

    final start = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => PlacePickerScreen(
          title: 'Neredesin?',
          prompt: 'Neredesin? Bulunduğun yeri söyle.',
          suggestedId: services.settings.lastNodeId,
        ),
      ),
    );
    if (start == null || !mounted) return;

    final dest = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => PlacePickerScreen(
          title: 'Nereye?',
          prompt: 'Nereye gitmek istiyorsun?',
          excludeId: start,
        ),
      ),
    );
    if (dest == null || !mounted) return;

    final legs = findRoute(map, start, dest);
    if (legs == null) {
      services.tts.say('Bu iki yer arasında kayıtlı bir yol yok.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GuidanceScreen(
          start: map.nodeById(start)!,
          destination: map.nodeById(dest)!,
          legs: legs,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final last = services.maps.map.nodeById(services.settings.lastNodeId);
    return Scaffold(
      appBar: AppBar(title: const Text('Kampüs Rehberi')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                '${services.maps.map.name}${last != null ? '\nSon konum: ${last.name}' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Colors.white70),
              ),
            ),
            Expanded(
              flex: 5,
              child: BigButton(
                label: 'Bir yere git',
                hint: 'Başlangıç ve hedef seçip sesli yönlendirme başlatır',
                icon: Icons.record_voice_over,
                expand: true,
                onPressed: _go,
              ),
            ),
            Expanded(
              flex: 2,
              child: BigButton(
                label: 'Kayıt modu\n(gönüllüler için)',
                icon: Icons.directions_walk,
                expand: true,
                background: const Color(0xFF64B5F6),
                onPressed: () => _open(const RecordScreen()),
              ),
            ),
            Expanded(
              flex: 2,
              child: Row(
                children: [
                  Expanded(
                    child: BigButton(
                      label: 'Harita',
                      icon: Icons.map,
                      expand: true,
                      background: Colors.white,
                      onPressed: () => _open(const MapManageScreen()),
                    ),
                  ),
                  Expanded(
                    child: BigButton(
                      label: 'Ayarlar',
                      icon: Icons.settings,
                      expand: true,
                      background: Colors.white,
                      onPressed: () => _open(const SettingsScreen()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
