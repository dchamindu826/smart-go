import 'dart:math' as math;

import '../data/sample_data.dart';

/// What the search box found.
class SearchResults {
  const SearchResults({
    this.buses = const [],
    this.trains = const [],
    this.places = const [],
    this.districts = const [],
    this.liveOnly = const [],
    this.from,
    this.to,
  });

  final List<BusRoute> buses;
  final List<TrainLine> trains;
  final List<Place> places;
  final List<District> districts;

  /// Buses sharing live right now that are not in the route list yet.
  final List<String> liveOnly;

  /// Set when the query reads like a trip, e.g. "nugegoda to pettah".
  final Place? from;
  final Place? to;

  bool get isTrip => from != null && to != null;
  bool get isEmpty => buses.isEmpty && trains.isEmpty && places.isEmpty && districts.isEmpty && liveOnly.isEmpty;
}

/// Smart search over bus numbers, places, stations and train lines, in English or Sinhala.
/// - "138" or "13" finds bus 138 (and other numbers that start the same way).
/// - "nuge", "නුගේ" or a small typo like "nugegda" finds Nugegoda and the buses through it.
/// - "nugegoda to pettah" (or "නුගේගොඩ සිට පිටකොටුව") finds buses and trains that go between both.
/// - "138 maharagama" keeps only results that match every word.
SearchResults smartSearch(String query, {Set<String> liveBusIds = const {}}) {
  final raw = query.trim();
  if (raw.isEmpty) return const SearchResults();

  final trip = _tripParts(raw);
  if (trip != null) {
    final from = _bestPlace(trip.$1);
    final to = _bestPlace(trip.$2);
    if (from != null && to != null && from.id != to.id) {
      return SearchResults(
        from: from,
        to: to,
        buses: busRoutes.where((r) => r.serves(from.id) && r.serves(to.id)).toList(),
        trains: trainLines.where((l) => l.serves(from.id) && l.serves(to.id)).toList(),
      );
    }
  }

  final tokens = normalize(raw).split(' ').where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return const SearchResults();

  final buses = <(BusRoute, double)>[];
  for (final r in busRoutes) {
    final score = _allTokens(tokens, (t) {
      final n = _numberScore(t, r.number);
      return math.max(n, _bestName(t, [for (final s in r.stops) placeById(s.place).name]));
    });
    if (score > 0) buses.add((r, score + (liveBusIds.contains(r.number) ? 5 : 0)));
  }
  buses.sort((a, b) => b.$2.compareTo(a.$2));

  final trains = <(TrainLine, double)>[];
  for (final l in trainLines) {
    final score = _allTokens(tokens, (t) => _bestName(t, [l.name, for (final s in l.stops) placeById(s.place).name]));
    if (score > 0) trains.add((l, score));
  }
  trains.sort((a, b) => b.$2.compareTo(a.$2));

  final places = <(Place, double)>[];
  for (final p in allPlaces) {
    final score = _allTokens(tokens, (t) => _bestName(t, [p.name]));
    if (score > 0) places.add((p, score));
  }
  places.sort((a, b) => b.$2.compareTo(a.$2));

  final dists = <(District, double)>[];
  for (final d in districts) {
    final score = _allTokens(tokens, (t) => _bestName(t, [d.name]));
    if (score > 0) dists.add((d, score));
  }
  dists.sort((a, b) => b.$2.compareTo(a.$2));

  final known = busRoutes.map((r) => r.number).toSet();
  final liveOnly = tokens.length == 1
      ? (liveBusIds.where((id) => !known.contains(id) && _numberScore(tokens.first, id) > 0).toList()..sort())
      : <String>[];

  return SearchResults(
    buses: [for (final b in buses) b.$1],
    trains: [for (final t in trains) t.$1],
    places: [for (final p in places.take(6)) p.$1],
    districts: [for (final d in dists.take(3)) d.$1],
    liveOnly: liveOnly,
  );
}

const allPlaces = places;

/// How well [query] matches a name, 0 for no match. Every word of the query must match.
double nameMatch(String query, Name name) {
  final tokens = normalize(query).split(' ').where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return 0;
  return _allTokens(tokens, (t) => _bestName(t, [name]));
}

/// Lower case, without punctuation; Sinhala letters are kept.
String normalize(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9඀-෿‍ ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Splits "A to B", "from A to B", "A - B", "A → B" and the Sinhala "A සිට B".
(String, String)? _tripParts(String raw) {
  var q = raw.toLowerCase().replaceAll('→', ' to ').replaceAll('->', ' to ');
  q = q.replaceFirst(RegExp(r'^\s*from\s+'), '');
  final parts = q.split(RegExp(r'\s+(?:to|-|සිට|දක්වා|වෙත)\s+|\s+(?:සිට|දක්වා)$'));
  final clean = parts.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
  if (clean.length != 2) return null;
  return (clean[0], clean[1]);
}

Place? _bestPlace(String text) {
  final tokens = normalize(text).split(' ').where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return null;
  Place? best;
  var bestScore = 0.0;
  for (final p in allPlaces) {
    final score = _allTokens(tokens, (t) => _bestName(t, [p.name]));
    if (score > bestScore) {
      best = p;
      bestScore = score;
    }
  }
  return best;
}

/// Sum of each token's score, or 0 when any token matches nothing.
double _allTokens(List<String> tokens, double Function(String) scoreOf) {
  var total = 0.0;
  for (final t in tokens) {
    final s = scoreOf(t);
    if (s <= 0) return 0;
    total += s;
  }
  return total;
}

double _numberScore(String token, String number) {
  final n = number.toLowerCase();
  if (token == n) return 120;
  if (RegExp(r'^[0-9]').hasMatch(token) && n.startsWith(token)) return 90;
  return 0;
}

double _bestName(String token, List<Name> names) {
  var best = 0.0;
  for (final n in names) {
    best = math.max(best, _textScore(token, n.en));
    best = math.max(best, _textScore(token, n.si));
  }
  return best;
}

double _textScore(String token, String text) {
  final norm = normalize(text);
  if (norm.isEmpty) return 0;
  if (norm == token) return 100;
  if (norm.startsWith(token)) return 80;
  final words = norm.split(' ');
  if (words.any((w) => w.startsWith(token))) return 70;
  if (token.length >= 3 && norm.contains(token)) return 50;
  // Allow small typos once a few letters are typed.
  if (token.length >= 4) {
    final allowed = token.length >= 7 ? 2 : 1;
    for (final w in words) {
      final prefix = w.length > token.length ? w.substring(0, token.length) : w;
      if (_editDistance(token, prefix, allowed) <= allowed) return 30;
      if (_editDistance(token, w, allowed) <= allowed) return 30;
    }
  }
  return 0;
}

/// Levenshtein distance, stopping early once it is above [limit].
int _editDistance(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      rowMin = math.min(rowMin, cur[j]);
    }
    if (rowMin > limit) return limit + 1;
    prev = cur;
  }
  return prev[b.length];
}
