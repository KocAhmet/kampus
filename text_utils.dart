import 'dart:math' as math;

import '../models/campus_map.dart';

// ---------------------------------------------------------------------------
// Yön (pusula) yardımcıları
// ---------------------------------------------------------------------------

/// Açıyı 0–360 aralığına getirir.
double normalizeDeg(double d) {
  final r = d % 360;
  return r < 0 ? r + 360 : r;
}

/// Hedef yön ile mevcut yön arasındaki fark (-180, 180].
/// Pozitif => sağa dönmek gerekir, negatif => sola.
double headingDelta(double target, double current) {
  var d = normalizeDeg(target) - normalizeDeg(current);
  while (d > 180) {
    d -= 360;
  }
  while (d <= -180) {
    d += 360;
  }
  return d;
}

/// Açıların dairesel ortalaması (359° ile 1°'nin ortalaması 0° olsun diye).
double circularMean(List<double> degs) {
  if (degs.isEmpty) return 0;
  double s = 0, c = 0;
  for (final d in degs) {
    final r = d * math.pi / 180;
    s += math.sin(r);
    c += math.cos(r);
  }
  return normalizeDeg(math.atan2(s, c) * 180 / math.pi);
}

/// Dönüş talimatı. [delta] = headingDelta(hedef, şimdiki).
String turnPhrase(double delta) {
  final a = delta.abs();
  if (a < 25) return 'Düz devam et';
  final side = delta > 0 ? 'sağa' : 'sola';
  if (a < 60) return 'Hafif $side dön';
  if (a < 135) return '${side[0].toUpperCase()}${side.substring(1)} dön';
  return 'Arkanı dön';
}

// ---------------------------------------------------------------------------
// Türkçe metin eşleştirme (sesli arama için)
// ---------------------------------------------------------------------------

const _trMap = {
  'ç': 'c',
  'ğ': 'g',
  'ı': 'i',
  'ö': 'o',
  'ş': 's',
  'ü': 'u',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

const _ones = {
  'bir': 1,
  'iki': 2,
  'uc': 3,
  'dort': 4,
  'bes': 5,
  'alti': 6,
  'yedi': 7,
  'sekiz': 8,
  'dokuz': 9,
};

const _tens = {
  'on': 10,
  'yirmi': 20,
  'otuz': 30,
  'kirk': 40,
  'elli': 50,
  'altmis': 60,
  'yetmis': 70,
  'seksen': 80,
  'doksan': 90,
};

/// Küçük harfe çevirir (Türkçe I/İ kuralıyla), aksanları kaldırır.
String foldTr(String input) {
  final lower = input.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  final sb = StringBuffer();
  for (final ch in lower.split('')) {
    sb.write(_trMap[ch] ?? ch);
  }
  return sb.toString();
}

/// "z on dört" -> "z 14", "yüz iki" -> "102"
String wordsToDigits(String folded) {
  final tokens = folded.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final out = <String>[];
  int? acc;
  void flush() {
    if (acc != null) {
      out.add(acc.toString());
      acc = null;
    }
  }

  for (final t in tokens) {
    if (t == 'sifir') {
      // "z sıfır iki" -> "z 0 2" -> z02
      flush();
      out.add('0');
    } else if (t == 'yuz') {
      acc = (acc == null || acc == 0) ? 100 : acc! * 100;
    } else if (_tens.containsKey(t)) {
      acc = (acc ?? 0) + _tens[t]!;
    } else if (_ones.containsKey(t)) {
      acc = (acc ?? 0) + _ones[t]!;
    } else {
      flush();
      out.add(t);
    }
  }
  flush();
  return out.join(' ');
}

/// Karşılaştırma için tam normalizasyon: harf+rakam dışındaki her şeyi atar.
/// "Z-14 Dersliği" ve "zet on dört dersliği" benzer hale gelir.
String normalizeForMatch(String input) {
  final folded = wordsToDigits(foldTr(input).replaceAll(RegExp(r'[^a-z0-9\s]'), ' '));
  return folded.replaceAll(RegExp(r'[^a-z0-9]'), '');
}

int _levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[b.length];
}

double _rawSimilarity(String q, String c) {
  if (q.isEmpty || c.isEmpty) return 0;
  if (q == c) return 1;
  if (c.contains(q) || q.contains(c)) {
    final ratio = math.min(q.length, c.length) / math.max(q.length, c.length);
    return 0.75 + 0.2 * ratio;
  }
  final dist = _levenshtein(q, c);
  return math.max(0, 1 - dist / math.max(q.length, c.length));
}

/// Aday ismin karşılaştırılacak biçimleri: tamamı, tek kelimeler ve ardışık
/// kelime çiftleri. Böylece "z on dört", "Z-14 Dersliği" ile eşleşir.
List<String> _variants(String candidate) {
  final folded = wordsToDigits(foldTr(candidate).replaceAll(RegExp(r'[^a-z0-9\s]'), ' '));
  final tokens = folded.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final result = <String>[tokens.join()];
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i].length >= 2) result.add(tokens[i]);
    if (i + 1 < tokens.length) result.add(tokens[i] + tokens[i + 1]);
  }
  return result;
}

/// 0..1 arası benzerlik puanı.
double similarity(String query, String candidate) {
  final q = normalizeForMatch(query);
  if (q.isEmpty) return 0;
  final variants = _variants(candidate);
  if (variants.first.isEmpty) return 0;
  var best = _rawSimilarity(q, variants.first);
  for (final v in variants.skip(1)) {
    best = math.max(best, _rawSimilarity(q, v) * 0.95);
  }
  return best;
}

class PlaceMatch {
  final MapNode node;
  final double score;
  const PlaceMatch(this.node, this.score);
}

/// Söylenen/yazılan ifadeyi haritadaki yerlerle eşleştirir (en iyi önce).
List<PlaceMatch> matchPlaces(String query, List<MapNode> places) {
  final results = <PlaceMatch>[];
  for (final p in places) {
    var best = similarity(query, p.name);
    for (final a in p.aliases) {
      best = math.max(best, similarity(query, a));
    }
    if (best > 0.45) results.add(PlaceMatch(p, best));
  }
  results.sort((a, b) => b.score.compareTo(a.score));
  return results;
}
