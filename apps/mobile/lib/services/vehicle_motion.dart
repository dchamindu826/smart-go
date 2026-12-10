import 'dart:math' as math;

import 'eta.dart';

/// A point and heading drawn on the map.
class MotionPoint {
  const MotionPoint(this.lat, this.lng, this.heading);

  final double lat;
  final double lng;

  /// Degrees from north, clockwise; null until the vehicle has moved.
  final double? heading;
}

class _Sample {
  _Sample(this.t, this.lat, this.lng, this.heading, this.speed);

  final DateTime t;
  final double lat;
  final double lng;
  final double? heading;
  final double speed;
}

/// Makes a vehicle move on the map at an even pace, the way navigation apps do.
///
/// GPS updates arrive every couple of seconds, not always on time. Instead of gliding to each
/// new point as it arrives (which looks like "go, stop, go, stop"), the vehicle is drawn a
/// short moment in the past ([delay]) and moved steadily along the points already received.
/// There is then always a next point to move towards, so it never pauses between updates.
///
/// - If updates stop, it keeps going along its heading at its speed for [coast], then waits.
/// - While stopped, small GPS wobbles inside the accuracy circle are ignored.
/// - Sideways jumps (lane to lane) are damped; jumps along the road are kept.
/// - A jump faster than any bus or train is treated as a fresh start: no slide across the map.
class VehicleMotion {
  /// How far behind the newest update the vehicle is drawn. A little more than the 2 s
  /// between updates, so the next point is nearly always already there.
  static const delay = Duration(milliseconds: 2600);

  /// How long the vehicle keeps moving on its own when updates stop.
  static const coast = Duration(milliseconds: 2500);

  /// Share of a sideways jump taken per update (the rest is treated as GPS error).
  static const sideways = 0.3;

  final _samples = <_Sample>[];

  bool get hasPosition => _samples.isNotEmpty;

  /// Adds a GPS update. [speed] is in m/s, [heading] in degrees, [accuracy] in metres.
  void add(double lat, double lng, {double? speed, double? heading, double? accuracy, DateTime? now}) {
    final t = now ?? DateTime.now();
    final v = speed ?? 0;
    final moving = v >= 1.0;
    final last = _samples.isEmpty ? null : _samples.last;

    if (last == null) {
      _samples.add(_Sample(t, lat, lng, heading, v));
      return;
    }
    if (!t.isAfter(last.t)) return; // out of order or repeated

    final jump = distanceMetres(last.lat, last.lng, lat, lng);
    final secs = math.max(t.difference(last.t).inMilliseconds / 1000, 0.5);
    if (jump / secs > 60) {
      // GPS glitch or a fresh start far away: show it there at once.
      _samples
        ..clear()
        ..add(_Sample(t, lat, lng, heading ?? last.heading, v));
      return;
    }

    if (!moving && jump <= math.max(12, accuracy ?? 12)) {
      // Stopped: keep the vehicle where it is.
      _samples.add(_Sample(t, last.lat, last.lng, last.heading, 0));
      _trim(t);
      return;
    }

    final h = moving ? (heading ?? _bearing(last.lat, last.lng, lat, lng) ?? last.heading) : last.heading;
    if (h != null && moving) {
      final rad = h * math.pi / 180;
      final cosLat = math.cos(last.lat * math.pi / 180);
      final dn = (lat - last.lat) * 111320;
      final de = (lng - last.lng) * 111320 * cosLat;
      final along = dn * math.cos(rad) + de * math.sin(rad);
      final side = -dn * math.sin(rad) + de * math.cos(rad);
      final keptSide = side * sideways;
      final fn = along * math.cos(rad) - keptSide * math.sin(rad);
      final fe = along * math.sin(rad) + keptSide * math.cos(rad);
      lat = last.lat + fn / 111320;
      lng = last.lng + fe / (111320 * cosLat);
    }
    _samples.add(_Sample(t, lat, lng, h, v));
    _trim(t);
  }

  void _trim(DateTime now) {
    // Keep the last 30 s: far more than is ever played back, and a short list.
    final keepFrom = now.subtract(const Duration(seconds: 30));
    while (_samples.length > 2 && _samples[1].t.isBefore(keepFrom)) {
      _samples.removeAt(0);
    }
  }

  /// Where to draw the vehicle at [now]; null before the first update.
  MotionPoint? at(DateTime now) {
    if (_samples.isEmpty) return null;
    final play = now.subtract(delay);
    final first = _samples.first;
    if (_samples.length == 1 || !play.isAfter(first.t)) {
      return MotionPoint(first.lat, first.lng, first.heading);
    }
    final last = _samples.last;
    if (play.isBefore(last.t)) {
      var i = 0;
      while (i < _samples.length - 2 && !play.isBefore(_samples[i + 1].t)) {
        i++;
      }
      final a = _samples[i];
      final b = _samples[i + 1];
      final span = b.t.difference(a.t).inMicroseconds;
      final f = span <= 0 ? 1.0 : (play.difference(a.t).inMicroseconds / span).clamp(0.0, 1.0);
      final lat = a.lat + (b.lat - a.lat) * f;
      final lng = a.lng + (b.lng - a.lng) * f;
      return MotionPoint(lat, lng, _turn(a.heading, b.heading, f));
    }

    // Past the newest update: keep going for a short while, then wait.
    var lat = last.lat;
    var lng = last.lng;
    final heading = last.heading;
    if (last.speed >= 1.0 && heading != null) {
      final extra = math.min(play.difference(last.t).inMilliseconds, coast.inMilliseconds) / 1000;
      final metres = last.speed * extra;
      final rad = heading * math.pi / 180;
      lat += metres * math.cos(rad) / 111320;
      lng += metres * math.sin(rad) / (111320 * math.cos(lat * math.pi / 180));
    }
    return MotionPoint(lat, lng, heading);
  }

  /// True while the vehicle is moving on screen, so the map needs redrawing.
  bool isMoving(DateTime now) {
    if (_samples.isEmpty) return false;
    final play = now.subtract(delay);
    final last = _samples.last;
    if (_samples.length > 1 && play.isBefore(last.t)) return true;
    return last.speed >= 1.0 && play.isBefore(last.t.add(coast));
  }

  static double? _turn(double? from, double? to, double f) {
    if (to == null) return from;
    if (from == null) return to;
    final diff = ((to - from + 540) % 360) - 180;
    return (from + diff * f + 360) % 360;
  }

  static double? _bearing(double lat1, double lng1, double lat2, double lng2) {
    if (distanceMetres(lat1, lng1, lat2, lng2) < 3) return null;
    double rad(double d) => d * math.pi / 180;
    final y = math.sin(rad(lng2 - lng1)) * math.cos(rad(lat2));
    final x = math.cos(rad(lat1)) * math.sin(rad(lat2)) - math.sin(rad(lat1)) * math.cos(rad(lat2)) * math.cos(rad(lng2 - lng1));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }
}
