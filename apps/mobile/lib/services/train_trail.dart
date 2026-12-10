import 'dart:math' as math;

import 'eta.dart';

/// Where a train's engine has been on screen, so its coaches can follow the same track.
/// Real trains report only the engine's position; the coaches are placed behind it along
/// this path, each one car-length further back.
class TrainTrail {
  TrainTrail();

  /// A new trail for a train first seen at this point: a straight stretch behind it along
  /// its heading, so the coaches show at once. Its real path replaces this as it moves.
  factory TrainTrail.behind(double lat, double lng, double? heading) {
    final trail = TrainTrail();
    if (heading == null) return trail;
    final rad = heading * math.pi / 180;
    for (final back in [800.0, 600.0, 400.0, 200.0]) {
      trail._points.add((
        lat - back * math.cos(rad) / 111320,
        lng - back * math.sin(rad) / (111320 * math.cos(lat * math.pi / 180)),
      ));
    }
    return trail;
  }

  /// Newest point last.
  final _points = <(double, double)>[];

  /// Longest path kept, in metres (enough for a whole train at any zoom).
  static const keepMetres = 4000.0;

  void add(double lat, double lng) {
    if (_points.isNotEmpty) {
      final last = _points.last;
      if (distanceMetres(last.$1, last.$2, lat, lng) < 1) return;
    }
    _points.add((lat, lng));
    // Drop the oldest points beyond [keepMetres].
    var total = 0.0;
    for (var i = _points.length - 1; i > 0; i--) {
      total += distanceMetres(_points[i].$1, _points[i].$2, _points[i - 1].$1, _points[i - 1].$2);
      if (total > keepMetres) {
        _points.removeRange(0, i - 1);
        break;
      }
    }
  }

  /// [count] cars behind the engine, [spacing] metres apart, as (lat, lng, heading).
  /// Cars past the start of the known path are left out.
  List<(double, double, double)> carsBehind(int count, double spacing) {
    final out = <(double, double, double)>[];
    if (_points.length < 2) return out;
    var want = spacing;
    var walked = 0.0;
    for (var i = _points.length - 1; i > 0 && out.length < count; i--) {
      final a = _points[i];
      final b = _points[i - 1];
      final seg = distanceMetres(a.$1, a.$2, b.$1, b.$2);
      while (seg > 0 && walked + seg >= want && out.length < count) {
        final f = (want - walked) / seg;
        final lat = a.$1 + (b.$1 - a.$1) * f;
        final lng = a.$2 + (b.$2 - a.$2) * f;
        out.add((lat, lng, _bearing(b.$1, b.$2, a.$1, a.$2)));
        want += spacing;
      }
      walked += seg;
    }
    return out;
  }

  static double _bearing(double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final y = math.sin(rad(lng2 - lng1)) * math.cos(rad(lat2));
    final x = math.cos(rad(lat1)) * math.sin(rad(lat2)) - math.sin(rad(lat1)) * math.cos(rad(lat2)) * math.cos(rad(lng2 - lng1));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }
}

/// Metres covered by one screen pixel at [zoom] and latitude [lat] (web map tiles).
double metresPerPixel(double zoom, double lat) =>
    156543.03392 * math.cos(lat * math.pi / 180) / math.pow(2, zoom);
