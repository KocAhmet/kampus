import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_rehberi/models/campus_map.dart';
import 'package:kampus_rehberi/services/guidance_controller.dart';
import 'package:kampus_rehberi/services/route_planner.dart';
import 'package:kampus_rehberi/utils/text_utils.dart';

CampusMap _sample() => CampusMap(name: 'test', nodes: [
      MapNode(id: 'a', name: 'Ana Giriş', type: PlaceType.entrance),
      MapNode(id: 'k', name: 'Dönüş 1', type: PlaceType.waypoint),
      MapNode(id: 'z1', name: 'Z-01 Dersliği', type: PlaceType.room),
      MapNode(id: 'z2', name: 'Z-02 Dersliği', type: PlaceType.room),
      MapNode(id: 'm', name: 'Merdiven', type: PlaceType.stairs),
    ], edges: [
      MapEdge(from: 'a', to: 'k', meters: 10, heading: 0),
      MapEdge(from: 'k', to: 'z1', meters: 6, heading: 90),
      MapEdge(from: 'z1', to: 'z2', meters: 6, heading: 90),
      MapEdge(from: 'k', to: 'm', meters: 5, heading: 270),
    ]);

void main() {
  group('Yön hesapları', () {
    test('headingDelta', () {
      expect(headingDelta(90, 0), 90);
      expect(headingDelta(0, 90), -90);
      expect(headingDelta(10, 350), 20);
      expect(headingDelta(350, 10), -20);
    });
    test('circularMean', () {
      expect(circularMean([350, 10]).round() % 360, 0);
    });
    test('turnPhrase', () {
      expect(turnPhrase(5), 'Düz devam et');
      expect(turnPhrase(90), 'Sağa dön');
      expect(turnPhrase(-90), 'Sola dön');
      expect(turnPhrase(170), 'Arkanı dön');
    });
  });

  group('Rota', () {
    test('en kısa yol ve ters yön', () {
      final legs = findRoute(_sample(), 'z2', 'm')!;
      expect(legs.map((l) => l.to.id).toList(), ['z1', 'k', 'm']);
      expect(legs.first.heading, 270); // z2 -> z1, kayıttaki 90'ın tersi
      expect(routeLength(legs), 17);
    });
    test('segmentler birleşir, derslik önünden geçilir', () {
      final legs = findRoute(_sample(), 'a', 'z2')!;
      final segs = GuidanceController.buildSegments(legs);
      expect(segs.length, 2); // kuzeye 10 m, sonra doğuya 12 m
      expect(segs[1].meters, 12);
      expect(segs[1].checkpoints.single.node.id, 'z1');
    });
    test('bağlantısız nokta', () {
      final map = _sample()..nodes.add(MapNode(id: 'x', name: 'Uzak'));
      expect(findRoute(map, 'a', 'x'), isNull);
    });
  });

  group('Sesli arama eşleştirme', () {
    final places = _sample().namedPlaces;
    test('sayı kelimeleri', () {
      expect(normalizeForMatch('Z on dört'), 'z14');
      expect(matchPlaces('z sıfır iki', places).first.node.id, 'z2');
    });
    test('yazım farkları', () {
      expect(matchPlaces('merdivene', places).first.node.id, 'm');
      expect(matchPlaces('ana giris', places).first.node.id, 'a');
    });
  });
}
