import '../data/sample_data.dart';
import 'eta.dart';

/// A place or a whole district, chosen as "From" or "To".
class Where {
  const Where.place(String id)
      : placeId = id,
        districtId = null;

  const Where.district(String id)
      : districtId = id,
        placeId = null;

  final String? placeId;
  final String? districtId;

  bool get isDistrict => districtId != null;

  /// Short text for saving, e.g. "p:nugegoda" or "d:galle".
  String get key => isDistrict ? 'd:$districtId' : 'p:$placeId';

  /// Reads [key] back; null for unknown or old values.
  static Where? parse(String? key) {
    if (key == null || key.length < 3) return null;
    final id = key.substring(2);
    if (key.startsWith('p:') && places.any((p) => p.id == id)) return Where.place(id);
    if (key.startsWith('d:') && districts.any((d) => d.id == id)) return Where.district(id);
    return null;
  }

  Set<String> get placeIds => isDistrict
      ? {for (final p in places) if (p.district == districtId) p.id}
      : {placeId!};

  String label(bool si) => isDistrict ? districtById(districtId!).name.of(si) : placeById(placeId!).name.of(si);

  @override
  bool operator ==(Object other) => other is Where && other.placeId == placeId && other.districtId == districtId;

  @override
  int get hashCode => Object.hash(placeId, districtId);
}

enum TripMode { all, bus, train }

/// One bus or train journey between the boarding and the leaving stop.
class Trip {
  const Trip({
    required this.code,
    required this.isTrain,
    required this.title,
    required this.towards,
    required this.stops,
    required this.onTimePct,
    required this.usualDelay,
    this.serviceName,
    this.operator,
  });

  /// Bus number, or the train line id.
  final String code;
  final bool isTrain;

  /// Line name for trains (e.g. "Coast line"); empty for buses.
  final Name title;

  /// Last stop in the direction of travel.
  final Place towards;

  /// Stops from boarding to leaving, with the time at each (minutes after midnight).
  final List<(Place, int)> stops;

  /// Usually on time, in percent, and the usual delay in minutes, learned from live GPS trips.
  final int onTimePct;
  final int usualDelay;

  /// Train name, e.g. "Ruhunu Kumari".
  final Name? serviceName;

  /// CTB or private, for buses.
  final Name? operator;

  /// Unique within one list of trips.
  String get id => '$code-${towards.id}-$leaves';

  Place get board => stops.first.$1;
  Place get alight => stops.last.$1;
  int get leaves => stops.first.$2;
  int get arrives => stops.last.$2;
  int get minutes => arrives - leaves;
}

const ctb = Name('CTB', 'ලංගම');
const privateBus = Name('Private', 'පුද්ගලික');

/// Minutes after midnight for "HH:MM".
int toMinutes(String hhmm) {
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// "HH:MM" for minutes after midnight.
String clock(int minutes) {
  final m = minutes % (24 * 60);
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

/// Stable small number from a text, so sample on-time figures stay the same between runs.
int _seed(String text) {
  var h = 7;
  for (final c in text.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h;
}

/// Buses and trains from [from] (to [to], when given), leaving at or after [after]
/// (minutes after midnight), earliest first.
List<Trip> findTrips({
  required Where from,
  Where? to,
  TripMode mode = TripMode.all,
  int after = 0,
  int limit = 40,
}) {
  final fromIds = from.placeIds;
  final toIds = to?.placeIds;
  final out = <Trip>[];

  // Works out the boarding and leaving stops for one direction of a route.
  (List<(Place, int)>, Place)? leg(List<Stop> stops, bool down) {
    final total = stops.last.minutes;
    final ordered = down
        ? [for (final s in stops) (s.place, s.minutes)]
        : [for (final s in stops.reversed) (s.place, total - s.minutes)];
    final i = ordered.indexWhere((s) => fromIds.contains(s.$1));
    if (i < 0 || i == ordered.length - 1) return null;
    var j = ordered.length - 1;
    if (toIds != null) {
      j = -1;
      for (var k = i + 1; k < ordered.length; k++) {
        if (toIds.contains(ordered[k].$1) && !fromIds.contains(ordered[k].$1)) {
          j = k;
          break;
        }
      }
      if (j < 0) return null;
    }
    return (
      [for (final s in ordered.sublist(i, j + 1)) (placeById(s.$1), s.$2)],
      placeById(ordered.last.$1),
    );
  }

  if (mode != TripMode.train) {
    for (final r in busRoutes) {
      for (final down in [true, false]) {
        final l = leg(r.stops, down);
        if (l == null) continue;
        final (path, towards) = l;
        var n = 0;
        for (var start = toMinutes(r.first); start <= toMinutes(r.last); start += r.every, n++) {
          if (start + path.first.$2 < after) continue;
          final seed = _seed('${r.number}$down$start');
          final private = n.isOdd && r.every <= 20;
          out.add(Trip(
            code: r.number,
            isTrain: false,
            title: const Name('', ''),
            towards: towards,
            operator: private ? privateBus : ctb,
            onTimePct: (private ? 60 : 72) + seed % 26,
            usualDelay: seed % 3 == 0 ? 0 : 1 + seed % (private ? 9 : 6),
            stops: [for (final s in path) (s.$1, start + s.$2)],
          ));
        }
      }
    }
  }

  if (mode != TripMode.bus) {
    for (final line in trainLines) {
      for (final down in [true, false]) {
        final l = leg(line.stops, down);
        if (l == null) continue;
        final (path, towards) = l;
        for (final service in line.services.where((s) => s.down == down)) {
          final start = toMinutes(service.time);
          if (start + path.first.$2 < after) continue;
          final seed = _seed('${line.id}${service.time}');
          out.add(Trip(
            code: line.id,
            isTrain: true,
            title: line.name,
            towards: towards,
            serviceName: service.name,
            onTimePct: 62 + seed % 33,
            usualDelay: seed % 4 == 0 ? 0 : 2 + seed % 12,
            stops: [for (final s in path) (s.$1, start + s.$2)],
          ));
        }
      }
    }
  }

  out.sort((a, b) => a.leaves.compareTo(b.leaves));
  return out.length > limit ? out.sublist(0, limit) : out;
}

/// The known place closest to a GPS position, and how far it is in metres.
(Place, double) nearestPlace(double lat, double lng, {bool stationOnly = false}) {
  Place? best;
  var bestD = double.infinity;
  for (final p in places) {
    if (stationOnly && !p.station) continue;
    final d = distanceMetres(lat, lng, p.lat, p.lng);
    if (d < bestD) {
      best = p;
      bestD = d;
    }
  }
  return (best!, bestD);
}
