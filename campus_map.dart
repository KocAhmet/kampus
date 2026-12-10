/// Kampüs haritası veri modeli.
///
/// Harita bir "graf" olarak tutulur:
///  - [MapNode]  : noktalar (giriş, derslik, merdiven, dönüş noktası...)
///  - [MapEdge]  : iki nokta arasındaki yürüme yolu (metre + pusula yönü)
///
/// Her kampüs/bina ayrı bir JSON dosyasıdır; böylece uygulama başka
/// üniversitelere de kolayca uyarlanabilir (modüler yapı).
library;

enum PlaceType {
  entrance,
  room,
  stairs,
  elevator,
  wc,
  office,
  cafe,
  waypoint,
  other,
}

extension PlaceTypeLabel on PlaceType {
  String get label {
    switch (this) {
      case PlaceType.entrance:
        return 'Giriş';
      case PlaceType.room:
        return 'Derslik';
      case PlaceType.stairs:
        return 'Merdiven';
      case PlaceType.elevator:
        return 'Asansör';
      case PlaceType.wc:
        return 'Tuvalet';
      case PlaceType.office:
        return 'Ofis';
      case PlaceType.cafe:
        return 'Kantin / Kafe';
      case PlaceType.waypoint:
        return 'Dönüş noktası';
      case PlaceType.other:
        return 'Diğer';
    }
  }

  static PlaceType parse(String? s) {
    return PlaceType.values.firstWhere(
      (t) => t.name == s,
      orElse: () => PlaceType.other,
    );
  }
}

class MapNode {
  final String id;
  String name;
  PlaceType type;

  /// Sesli aramada eşleşmesi için başka isimler ("z on dört", "bilgisayar lab" ...)
  List<String> aliases;

  /// Varınca okunacak dokunsal/işitsel ipucu ("Kapının sağında yangın tüpü var")
  String hint;

  MapNode({
    required this.id,
    required this.name,
    this.type = PlaceType.other,
    List<String>? aliases,
    this.hint = '',
  }) : aliases = aliases ?? [];

  bool get isWaypoint => type == PlaceType.waypoint;

  factory MapNode.fromJson(Map<String, dynamic> j) => MapNode(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        type: PlaceTypeLabel.parse(j['type'] as String?),
        aliases: ((j['aliases'] ?? []) as List).map((e) => e.toString()).toList(),
        hint: (j['hint'] ?? '') as String,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'aliases': aliases,
        'hint': hint,
      };
}

class MapEdge {
  final String from;
  final String to;

  /// Yolun uzunluğu (metre). Kaydeden kişinin adım sayısı × adım uzunluğu.
  double meters;

  /// from -> to yönünde yürürken pusula yönü (derece, 0 = kuzey, 90 = doğu).
  double heading;

  MapEdge({
    required this.from,
    required this.to,
    required this.meters,
    required this.heading,
  });

  factory MapEdge.fromJson(Map<String, dynamic> j) => MapEdge(
        from: j['from'] as String,
        to: j['to'] as String,
        meters: (j['meters'] as num).toDouble(),
        heading: (j['heading'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': to,
        'meters': double.parse(meters.toStringAsFixed(2)),
        'heading': double.parse(heading.toStringAsFixed(1)),
      };
}

/// Bir noktadan komşusuna giden yön (yollar iki yönlüdür).
class Neighbor {
  final String to;
  final double meters;
  final double heading;
  const Neighbor(this.to, this.meters, this.heading);
}

class CampusMap {
  String name;
  final List<MapNode> nodes;
  final List<MapEdge> edges;

  CampusMap({required this.name, List<MapNode>? nodes, List<MapEdge>? edges})
      : nodes = nodes ?? [],
        edges = edges ?? [];

  factory CampusMap.empty([String name = 'Yeni harita']) => CampusMap(name: name);

  factory CampusMap.fromJson(Map<String, dynamic> j) {
    final map = CampusMap(
      name: (j['name'] ?? 'Harita') as String,
      nodes: ((j['nodes'] ?? []) as List)
          .map((e) => MapNode.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      edges: ((j['edges'] ?? []) as List)
          .map((e) => MapEdge.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
    // Var olmayan noktalara giden bozuk yolları temizle
    final ids = map.nodes.map((n) => n.id).toSet();
    map.edges.removeWhere((e) => !ids.contains(e.from) || !ids.contains(e.to));
    return map;
  }

  Map<String, dynamic> toJson() => {
        'format': 'kampus-rehberi',
        'version': 1,
        'name': name,
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'edges': edges.map((e) => e.toJson()).toList(),
      };

  MapNode? nodeById(String? id) {
    if (id == null) return null;
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Sesle aranabilecek, isimli yerler (dönüş noktaları hariç).
  List<MapNode> get namedPlaces {
    final list = nodes.where((n) => !n.isWaypoint).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  List<Neighbor> neighbors(String id) {
    final result = <Neighbor>[];
    for (final e in edges) {
      if (e.from == id) {
        result.add(Neighbor(e.to, e.meters, e.heading));
      } else if (e.to == id) {
        result.add(Neighbor(e.from, e.meters, (e.heading + 180) % 360));
      }
    }
    return result;
  }

  void removeNode(String id) {
    nodes.removeWhere((n) => n.id == id);
    edges.removeWhere((e) => e.from == id || e.to == id);
  }

  static String newId() => 'n${DateTime.now().microsecondsSinceEpoch}';
}
