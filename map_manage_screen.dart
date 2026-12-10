import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../models/campus_map.dart';

/// Harita yönetimi: yerleri listele/sil, haritayı paylaş (JSON), içe aktar.
/// Başka bir üniversite kendi binasını kaydedip JSON'u paylaşabilir (modülerlik).
class MapManageScreen extends StatefulWidget {
  const MapManageScreen({super.key});

  @override
  State<MapManageScreen> createState() => _MapManageScreenState();
}

class _MapManageScreenState extends State<MapManageScreen> {
  CampusMap get _map => services.maps.map;

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    services.tts.say(text);
  }

  Future<bool> _confirm(String question) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(question, style: const TextStyle(fontSize: 20)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hayır')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Evet')),
        ],
      ),
    );
    return r == true;
  }

  Future<String?> _textDialog(String title, {String initial = '', int maxLines = 1}) async {
    final c = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, maxLines: maxLines),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Tamam')),
        ],
      ),
    );
    c.dispose();
    return r;
  }

  Future<void> _rename() async {
    final r = await _textDialog('Harita adı', initial: _map.name);
    if (r == null || r.trim().isEmpty) return;
    _map.name = r.trim();
    await services.maps.save();
    if (mounted) setState(() {});
  }

  Future<void> _export() async {
    await Clipboard.setData(ClipboardData(text: services.maps.exportJson()));
    if (mounted) _snack('Harita panoya kopyalandı. WhatsApp ya da e-postaya yapıştırıp paylaşabilirsin.');
  }

  Future<void> _import() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = await _textDialog('Harita JSON\'unu yapıştır', initial: clip?.text ?? '', maxLines: 8);
    if (text == null || !mounted) return;
    if (!await _confirm('Mevcut harita silinip bu harita yüklensin mi?')) return;
    try {
      await services.maps.importJson(text);
      if (mounted) {
        setState(() {});
        _snack('Harita yüklendi: ${_map.name}');
      }
    } catch (e) {
      if (mounted) _snack('Harita yüklenemedi: geçersiz içerik.');
    }
  }

  Future<void> _reset() async {
    if (!await _confirm('Örnek haritaya dönülsün mü? Kaydettiğin yerler silinir.')) return;
    await services.maps.resetToSample();
    services.settings.lastNodeId = null;
    if (mounted) setState(() {});
  }

  Future<void> _newEmpty() async {
    final name = await _textDialog('Yeni haritanın adı', initial: 'Fakültem');
    if (name == null || name.trim().isEmpty || !mounted) return;
    if (!await _confirm('Mevcut harita silinip boş harita oluşturulsun mu?')) return;
    await services.maps.createEmpty(name.trim());
    services.settings.lastNodeId = null;
    if (mounted) setState(() {});
  }

  Future<void> _edit(MapNode n) async {
    final name = await _textDialog('Yer adı', initial: n.name);
    if (name == null || !mounted) return;
    final aliases = await _textDialog('Diğer adları (virgülle)', initial: n.aliases.join(', '));
    if (aliases == null || !mounted) return;
    final hint = await _textDialog('Dokunsal ipucu', initial: n.hint, maxLines: 2);
    if (hint == null) return;
    if (name.trim().isNotEmpty) n.name = name.trim();
    n.aliases = aliases.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    n.hint = hint.trim();
    await services.maps.save();
    if (mounted) setState(() {});
  }

  Future<void> _delete(MapNode n) async {
    if (!await _confirm('${n.name} ve ona bağlı yollar silinsin mi?')) return;
    _map.removeNode(n.id);
    await services.maps.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final places = _map.namedPlaces;
    final waypoints = _map.nodes.length - places.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Harita'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Harita işlemleri',
            onSelected: (v) {
              switch (v) {
                case 'rename':
                  _rename();
                case 'export':
                  _export();
                case 'import':
                  _import();
                case 'new':
                  _newEmpty();
                case 'reset':
                  _reset();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Haritayı yeniden adlandır')),
              PopupMenuItem(value: 'export', child: Text('Paylaş (panoya kopyala)')),
              PopupMenuItem(value: 'import', child: Text('İçe aktar (yapıştır)')),
              PopupMenuItem(value: 'new', child: Text('Yeni boş harita')),
              PopupMenuItem(value: 'reset', child: Text('Örnek haritaya dön')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          ListTile(
            title: Text(_map.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            subtitle: Text('${places.length} yer • $waypoints dönüş noktası • ${_map.edges.length} yol'),
          ),
          const Divider(color: Colors.white24),
          Expanded(
            child: places.isEmpty
                ? const Center(child: Text('Henüz yer yok. Kayıt modundan ekleyin.'))
                : ListView.builder(
                    itemCount: places.length,
                    itemBuilder: (_, i) {
                      final n = places[i];
                      final links = _map.neighbors(n.id).length;
                      return ListTile(
                        title: Text(n.name),
                        subtitle: Text('${n.type.label} • $links bağlantı'
                            '${n.hint.isNotEmpty ? '\n${n.hint}' : ''}'),
                        onTap: () => _edit(n),
                        trailing: IconButton(
                          tooltip: '${n.name} sil',
                          icon: const Icon(Icons.delete, color: Colors.redAccent),
                          onPressed: () => _delete(n),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
