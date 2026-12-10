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
    trail._seed(lat, lng, heading);
    return trail;
  }

  /// Newest point last.
  final _points = <(double, double)>[];

  /// Longest path kept, in metres (enough for a whole train at any zoom).
  static const keepMetres = 4000.0;

  /// Length of the straight stretch a new trail starts with, in metres.
  static const seedMetres = 2500.0;

  void _seed(double lat, double lng, double? heading) {
    _points.clear();
    if (heading == null) return;
    final rad = heading * math.pi / 180;
    for (var back = seedMetres; back > 0; back -= 250) {
      _points.add((
        lat - back * math.cos(rad) / 111320,
        lng - back * math.sin(rad) / (111320 * math.cos(lat * math.pi / 180)),
      ));
    }
  }

  /// Records the engine at this point. [heading] is used only when the train has turned
  /// round and its trail has to start again.
  void add(double lat, double lng, [double? heading]) {
    if (_points.isNotEmpty) {
      final last = _points.last;
      if (distanceMetres(last.$1, last.$2, lat, lng) < 1) return;
    }
    // Facing the other way from the way the trail runs: the train has turned round at the
    // end of its line. Start a new trail behind it.
    if (heading != null && _points.length >= 2) {
      final a = _points[_points.length - 2], b = _points.last;
      final along = _bearing(a.$1, a.$2, b.$1, b.$2);
      final turn = ((heading - along) % 360 + 360) % 360;
      if (turn > 120 && turn < 240) _seed(lat, lng, heading);
    }
    // A point behind the newest one (a position corrected backwards, or GPS noise) would
    // fold the path back on itself and pile the coaches up: drop the points it passes.
    while (_points.length >= 2 && _goesBack(_points[_points.length - 2], _points.last, (lat, lng))) {
      _points.removeLast();
    }
    // Nothing left to follow: start again behind the train.
    if (_points.length < 2 && heading != null) _seed(lat, lng, heading);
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

  /// Whether moving from [b] to [c] reverses the direction of travel from [a] to [b].
  static bool _goesBack((double, double) a, (double, double) b, (double, double) c) {
    final k = math.cos(b.$1 * math.pi / 180);
    final dx1 = (b.$2 - a.$2) * k, dy1 = b.$1 - a.$1;
    final dx2 = (c.$2 - b.$2) * k, dy2 = c.$1 - b.$1;
    return dx1 * dx2 + dy1 * dy2 < 0;
  }

  /// The point [back] metres behind the engine along the path, or null past its start.
  (double, double)? _pointBack(double back) {
    var walked = 0.0;
    for (var i = _points.length - 1; i > 0; i--) {
      final a = _points[i];
      final b = _points[i - 1];
      final seg = distanceMetres(a.$1, a.$2, b.$1, b.$2);
      if (seg > 0 && walked + seg >= back) {
        final f = (back - walked) / seg;
        return (a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f);
      }
      walked += seg;
    }
    return back <= 0 && _points.isNotEmpty ? _points.last : null;
  }

  /// [count] cars behind the engine, [spacing] metres apart (centre to centre), as
  /// (lat, lng, heading). Each car rests with both ends on the path, like a coach on its
  /// bogies, so it points along the track through curves. Cars past the start of the
  /// known path are left out.
  List<(double, double, double)> carsBehind(int count, double spacing) {
    final out = <(double, double, double)>[];
    if (_points.length < 2 || spacing <= 0) return out;
    final half = spacing * 0.48;
    for (var i = 1; i <= count; i++) {
      final front = _pointBack(i * spacing - half);
      final back = _pointBack(i * spacing + half);
      if (front == null || back == null) break;
      out.add((
        (front.$1 + back.$1) / 2,
        (front.$2 + back.$2) / 2,
        _bearing(back.$1, back.$2, front.$1, front.$2),
      ));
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
