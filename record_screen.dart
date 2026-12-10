import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app_services.dart';
import '../models/campus_map.dart';
import '../utils/text_utils.dart';
import '../widgets/big_button.dart';
import 'place_picker_screen.dart';

/// Kayıt modu: gören bir gönüllü yürür, uygulama adım + yön kaydederek
/// haritayı kendisi çizer. Önemli yerlerde durup isim verilir.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _UndoEntry {
  final MapEdge edge;
  final MapNode? createdNode;
  final MapNode previousNode;
  final int steps;
  final List<double> headings;
  _UndoEntry(this.edge, this.createdNode, this.previousNode, this.steps, this.headings);
}

class _RecordScreenState extends State<RecordScreen> {
  MapNode? _lastNode;
  int _steps = 0;
  final List<double> _headings = [];
  final List<_UndoEntry> _history = [];
  StreamSubscription<int>? _sub;
  Timer? _ticker;
  int? _lastTotal;
  int _waypointCounter = 1;

  CampusMap get _map => services.maps.map;
  double get _meters => _steps * services.settings.stepLength;

  @override
  void initState() {
    super.initState();
    _waypointCounter = _map.nodes.where((n) => n.isWaypoint).length + 1;
    WakelockPlus.enable();
    services.motion.start();
    _sub = services.motion.steps.listen(_onStep);
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _sub?.cancel();
    _ticker?.cancel();
    services.motion.stop();
    super.dispose();
  }

  void _onStep(int total) {
    final diff = _lastTotal == null ? 1 : total - _lastTotal!;
    _lastTotal = total;
    if (_lastNode == null || diff <= 0) return;
    _steps += diff;
    if (services.motion.hasHeading) {
      for (var i = 0; i < diff; i++) {
        _headings.add(services.motion.heading);
      }
    }
  }

  // ------------------------------------------------------------ başlangıç

  Future<void> _startFromExisting() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const PlacePickerScreen(
          title: 'Başlangıç',
          prompt: 'Kayda hangi yerden başlıyorsun?',
          includeWaypoints: true,
        ),
      ),
    );
    if (id == null || !mounted) return;
    _begin(_map.nodeById(id)!);
  }

  Future<void> _startNew() async {
    final node = await _placeDialog(title: 'Başlangıç yeri');
    if (node == null || !mounted) return;
    _map.nodes.add(node);
    await services.maps.save();
    _begin(node);
  }

  void _begin(MapNode node) {
    setState(() {
      _lastNode = node;
      _steps = 0;
      _headings.clear();
    });
    services.tts.say('Kayıt başladı: ${node.name}. Telefonu önünde düz tut ve yürü.');
  }

  // ------------------------------------------------------------ nokta ekleme

  Future<void> _commit(MapNode node, {required bool isNew}) async {
    final prev = _lastNode!;
    if (_steps < 2) {
      services.tts.say('Henüz yürümedin. Önce yürü, sonra nokta ekle.');
      return;
    }
    if (node.id == prev.id) {
      services.tts.say('Aynı noktaya bağlayamazsın.');
      return;
    }
    final heading = _headings.isEmpty ? services.motion.heading : circularMean(_headings);
    final edge = MapEdge(from: prev.id, to: node.id, meters: _meters, heading: heading);

    if (isNew) _map.nodes.add(node);
    _map.edges.add(edge);
    _history.add(_UndoEntry(edge, isNew ? node : null, prev, _steps, List.of(_headings)));
    await services.maps.save();

    services.tts.say('${node.name} kaydedildi. ${_meters.round()} metre.');
    setState(() {
      _lastNode = node;
      _steps = 0;
      _headings.clear();
    });
  }

  Future<void> _addWaypoint() async {
    final node = MapNode(
      id: CampusMap.newId(),
      name: 'Dönüş ${_waypointCounter++}',
      type: PlaceType.waypoint,
    );
    await _commit(node, isNew: true);
  }

  Future<void> _addPlace() async {
    final node = await _placeDialog(title: 'Yeni yer');
    if (node == null) return;
    await _commit(node, isNew: true);
  }

  Future<void> _arriveExisting() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => PlacePickerScreen(
          title: 'Hangi yere vardın?',
          prompt: 'Haritada zaten olan hangi yere vardın?',
          excludeId: _lastNode?.id,
          includeWaypoints: true,
        ),
      ),
    );
    if (id == null || !mounted) return;
    await _commit(_map.nodeById(id)!, isNew: false);
  }

  Future<void> _undo() async {
    if (_history.isEmpty) return;
    final u = _history.removeLast();
    _map.edges.remove(u.edge);
    if (u.createdNode != null) _map.removeNode(u.createdNode!.id);
    await services.maps.save();
    setState(() {
      _lastNode = u.previousNode;
      _steps = u.steps;
      _headings
        ..clear()
        ..addAll(u.headings);
    });
    services.tts.say('Son nokta geri alındı.');
  }

  void _resetCounter() {
    setState(() {
      _steps = 0;
      _headings.clear();
    });
    services.tts.say('Adım sayacı sıfırlandı.');
  }

  // ------------------------------------------------------------ yer bilgisi penceresi

  Future<MapNode?> _placeDialog({required String title}) async {
    final name = TextEditingController();
    final aliases = TextEditingController();
    final hint = TextEditingController();
    var type = PlaceType.room;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Ad (ör. Z-14 Dersliği)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<PlaceType>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Tür'),
                  items: PlaceType.values
                      .where((t) => t != PlaceType.waypoint)
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                      .toList(),
                  onChanged: (v) => setD(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: aliases,
                  decoration: const InputDecoration(
                    labelText: 'Diğer adları (virgülle)',
                    hintText: 'z on dört, bilgisayar lab',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hint,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Dokunsal ipucu (isteğe bağlı)',
                    hintText: 'Kapının sağında yangın tüpü var',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );

    final n = name.text.trim();
    final result = (ok == true && n.isNotEmpty)
        ? MapNode(
            id: CampusMap.newId(),
            name: n,
            type: type,
            aliases: aliases.text
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList(),
            hint: hint.text.trim(),
          )
        : null;
    name.dispose();
    aliases.dispose();
    hint.dispose();
    return result;
  }

  // ------------------------------------------------------------ arayüz

  @override
  Widget build(BuildContext context) {
    final m = services.motion;
    final recording = _lastNode != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt modu')),
      body: SafeArea(
        child: !recording
            ? Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Gören bir gönüllü telefonu önünde, ekran yukarı bakacak şekilde düz tutarak yürür. '
                      'Her derslik kapısında, merdivende ve dönüşte durup nokta ekler.',
                      style: TextStyle(fontSize: 18, color: Colors.white70),
                    ),
                  ),
                  Expanded(
                    child: BigButton(
                      label: 'Yeni bir yerden başla',
                      icon: Icons.add_location_alt,
                      expand: true,
                      onPressed: _startNew,
                    ),
                  ),
                  Expanded(
                    child: BigButton(
                      label: 'Haritadaki bir yerden başla',
                      icon: Icons.place,
                      expand: true,
                      background: Colors.white,
                      onPressed: _map.nodes.isEmpty ? null : _startFromExisting,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    color: const Color(0xFF1E1E1E),
                    child: Column(
                      children: [
                        Text('Son nokta: ${_lastNode!.name}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(
                          'Adım: $_steps  •  ${_meters.toStringAsFixed(1)} m  •  '
                          'Yön: ${m.hasHeading ? '${m.heading.round()}°' : '—'}',
                          style: const TextStyle(fontSize: 20),
                        ),
                        Text('Toplam adım (sensör): ${m.totalSteps}',
                            style: const TextStyle(fontSize: 14, color: Colors.white54)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: BigButton(
                      label: 'Yer ekle\n(derslik, kapı, merdiven…)',
                      icon: Icons.add_location_alt,
                      expand: true,
                      onPressed: _addPlace,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Row(
                      children: [
                        Expanded(
                          child: BigButton(
                            label: 'Dönüş noktası',
                            icon: Icons.turn_right,
                            expand: true,
                            background: const Color(0xFF64B5F6),
                            onPressed: _addWaypoint,
                          ),
                        ),
                        Expanded(
                          child: BigButton(
                            label: 'Kayıtlı yere vardım',
                            icon: Icons.merge_type,
                            expand: true,
                            background: const Color(0xFF64B5F6),
                            onPressed: _arriveExisting,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Row(
                      children: [
                        Expanded(
                          child: BigButton(
                            label: 'Geri al',
                            expand: true,
                            background: Colors.white,
                            onPressed: _history.isEmpty ? null : _undo,
                          ),
                        ),
                        Expanded(
                          child: BigButton(
                            label: 'Sayacı sıfırla',
                            expand: true,
                            background: Colors.white,
                            onPressed: _resetCounter,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: BigButton(
                      label: 'Kaydı bitir',
                      expand: true,
                      background: const Color(0xFFE57373),
                      onPressed: () {
                        services.tts.say('Kayıt bitti. Harita kaydedildi.');
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
