import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../models/campus_map.dart';

/// Aktif haritayı telefonda saklar, içe/dışa aktarır.
class MapRepository extends ChangeNotifier {
  static const sampleAsset = 'assets/maps/ornek_fakulte.json';

  CampusMap map = CampusMap.empty();

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/aktif_harita.json');
  }

  Future<void> load() async {
    try {
      final f = await _file();
      if (await f.exists()) {
        map = CampusMap.fromJson(
            Map<String, dynamic>.from(jsonDecode(await f.readAsString()) as Map));
        notifyListeners();
        return;
      }
    } catch (_) {
      // Dosya bozuksa örnek haritaya dön
    }
    await resetToSample();
  }

  Future<void> resetToSample() async {
    final s = await rootBundle.loadString(sampleAsset);
    map = CampusMap.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    await save();
  }

  Future<void> createEmpty(String name) async {
    map = CampusMap.empty(name);
    await save();
  }

  Future<void> save() async {
    final f = await _file();
    await f.writeAsString(exportJson());
    notifyListeners();
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert(map.toJson());

  /// Geçersiz JSON'da FormatException fırlatır.
  Future<void> importJson(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw const FormatException('Harita JSON nesnesi değil');
    final m = CampusMap.fromJson(Map<String, dynamic>.from(decoded));
    if (m.nodes.isEmpty) throw const FormatException('Haritada hiç nokta yok');
    map = m;
    await save();
  }
}
