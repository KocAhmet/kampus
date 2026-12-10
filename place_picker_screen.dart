import 'package:flutter/material.dart';

import '../app_services.dart';
import '../models/campus_map.dart';
import '../utils/text_utils.dart';
import '../widgets/big_button.dart';

/// Sesle ya da listeden yer seçme ekranı. Seçilen yerin id'sini döndürür.
class PlacePickerScreen extends StatefulWidget {
  final String title;
  final String prompt;
  final String? suggestedId;
  final String? excludeId;
  final bool includeWaypoints;

  const PlacePickerScreen({
    super.key,
    required this.title,
    required this.prompt,
    this.suggestedId,
    this.excludeId,
    this.includeWaypoints = false,
  });

  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  final _search = TextEditingController();
  bool _listening = false;
  List<MapNode>? _filtered;

  List<MapNode> get _all {
    final map = services.maps.map;
    final list = widget.includeWaypoints ? [...map.nodes] : map.namedPlaces;
    list.removeWhere((n) => n.id == widget.excludeId);
    return list;
  }

  MapNode? get _suggested {
    final n = services.maps.map.nodeById(widget.suggestedId);
    if (n == null || n.id == widget.excludeId) return null;
    return n;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = _suggested;
      final extra = s != null ? ' Son bulunduğun yer ${s.name}; onu seçmek için ikinci düğmeye dokun.' : '';
      services.tts.say('${widget.prompt} Söylemek için ekranın üstündeki büyük düğmeye dokun.$extra');
    });
  }

  @override
  void dispose() {
    _search.dispose();
    services.speech.stop();
    super.dispose();
  }

  void _pick(MapNode n) {
    services.tts.say('${n.name} seçildi.');
    Navigator.pop(context, n.id);
  }

  Future<void> _listen() async {
    if (_listening) return;
    setState(() => _listening = true);
    await services.tts.say('Dinliyorum.');
    final heard = await services.speech.listenOnce();
    if (!mounted) return;
    setState(() => _listening = false);

    if (heard == null) {
      services.tts.say('Anlayamadım. Tekrar dene ya da listeden seç.');
      return;
    }
    _applyQuery(heard, spoken: true);
  }

  void _applyQuery(String query, {bool spoken = false}) {
    if (query.trim().isEmpty) {
      setState(() => _filtered = null);
      return;
    }
    final matches = matchPlaces(query, _all);
    setState(() => _filtered = matches.map((m) => m.node).toList());
    if (!spoken) return;

    if (matches.isEmpty) {
      services.tts.say('"$query" diye bir yer bulamadım. Tekrar dene.');
    } else if (matches.length == 1 ||
        (matches.first.score >= 0.9 && matches.first.score - matches[1].score > 0.1)) {
      _pick(matches.first.node);
    } else {
      final names = matches.take(3).map((m) => m.node.name).join(', ');
      services.tts.say('Birden fazla yer buldum: $names. Listeden seç ya da daha açık söyle.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered ?? _all;
    final suggested = _suggested;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 170,
              child: BigButton(
                label: _listening ? 'Dinliyorum…' : 'Sesle söyle',
                hint: widget.prompt,
                icon: _listening ? Icons.hearing : Icons.mic,
                expand: true,
                onPressed: _listening ? null : _listen,
              ),
            ),
            if (suggested != null)
              SizedBox(
                height: 100,
                child: BigButton(
                  label: 'Son konum: ${suggested.name}',
                  expand: true,
                  background: const Color(0xFF81C784),
                  onPressed: () => _pick(suggested),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: TextField(
                controller: _search,
                style: const TextStyle(fontSize: 22),
                decoration: const InputDecoration(
                  labelText: 'Yazarak ara',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _applyQuery,
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('Yer bulunamadı'))
                  : ListView.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white24),
                      itemBuilder: (_, i) {
                        final n = list[i];
                        return ListTile(
                          minVerticalPadding: 16,
                          title: Text(n.name),
                          subtitle: Text(n.type.label),
                          onTap: () => _pick(n),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
