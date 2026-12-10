import '../models/campus_map.dart';

/// Rotadaki tek bir parça: bir noktadan komşu noktaya.
class RouteLeg {
  final MapNode from;
  final MapNode to;
  final double meters;
  final double heading;
  const RouteLeg(this.from, this.to, this.meters, this.heading);
}

/// Dijkstra algoritması ile en kısa yolu bulur.
/// Yol yoksa null döner. Başlangıç = hedef ise boş liste döner.
List<RouteLeg>? findRoute(CampusMap map, String startId, String goalId) {
  if (map.nodeById(startId) == null || map.nodeById(goalId) == null) return null;
  if (startId == goalId) return [];

  final dist = <String, double>{startId: 0};
  final prev = <String, String>{};
  final prevHeading = <String, double>{};
  final prevMeters = <String, double>{};
  final visited = <String>{};

  while (true) {
    // En küçük mesafeli, ziyaret edilmemiş noktayı seç (küçük haritalar için yeterli)
    String? current;
    double best = double.infinity;
    dist.forEach((id, d) {
      if (!visited.contains(id) && d < best) {
        best = d;
        current = id;
      }
    });
    if (current == null) return null; // ulaşılamıyor
    final cur = current!;
    if (cur == goalId) break;
    visited.add(cur);

    for (final nb in map.neighbors(cur)) {
      if (visited.contains(nb.to)) continue;
      final nd = best + nb.meters;
      if (nd < (dist[nb.to] ?? double.infinity)) {
        dist[nb.to] = nd;
        prev[nb.to] = cur;
        prevHeading[nb.to] = nb.heading;
        prevMeters[nb.to] = nb.meters;
      }
    }
  }

  final legs = <RouteLeg>[];
  var at = goalId;
  while (at != startId) {
    final p = prev[at]!;
    legs.add(RouteLeg(map.nodeById(p)!, map.nodeById(at)!, prevMeters[at]!, prevHeading[at]!));
    at = p;
  }
  return legs.reversed.toList();
}

double routeLength(List<RouteLeg> legs) =>
    legs.fold(0.0, (sum, l) => sum + l.meters);
