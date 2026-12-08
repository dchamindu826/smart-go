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

/// Makes a vehicle glide on the map instead of jumping every time a GPS update arrives.
///
/// - Each update starts a glide from where the vehicle is drawn now to the new point,
///   taking about as long as the gap between updates, so it never stops between them.
/// - If the next update is late, the vehicle keeps going along its heading at its speed
///   for a short while, then waits.
/// - While stopped, small GPS wobbles inside the accuracy circle are ignored.
/// - The heading turns smoothly, the short way round, and only changes while moving.
class VehicleMotion {
  /// How far past the last update the vehicle keeps moving on its own.
  static const coast = Duration(milliseconds: 2500);

  /// Share of a sideways jump taken per update (the rest is treated as GPS error).
  static const sideways = 0.3;

  double? _fromLat, _fromLng, _toLat, _toLng;
  double? _fromHeading, _toHeading;
  DateTime? _start;
  Duration _glide = const Duration(seconds: 2);
  DateTime? _lastUpdate;
  double _speed = 0;

  bool get hasPosition => _toLat != null;

  /// Adds a GPS update. [speed] is in m/s, [heading] in degrees, [accuracy] in metres.
  void add(double lat, double lng, {double? speed, double? heading, double? accuracy, DateTime? now}) {

    final t = now ?? DateTime.now();
    final current = at(t);
    final moving = (speed ?? 0) >= 1.0;

    if (current != null && !moving) {
      // Stopped: ignore wobble inside the accuracy circle (at least 12 m).
      final wobble = distanceMetres(current.lat, current.lng, lat, lng);
      if (wobble <= math.max(12, accuracy ?? 12)) {
        _freezeAt(current, t);
        _speed = 0;
        _lastUpdate = t;
        return;
      }
    }

    final gap = _lastUpdate == null ? const Duration(seconds: 2) : t.difference(_lastUpdate!);
    _lastUpdate = t;
    _speed = speed ?? 0;

    if (current == null) {
      _fromLat = _toLat = lat;
      _fromLng = _toLng = lng;
      _fromHeading = _toHeading = heading;
      _start = t;
      return;
    }

    // A jump faster than any bus or train (over 60 m/s) is a GPS glitch or a fresh start: no glide.
    final jump = distanceMetres(current.lat, current.lng, lat, lng);
    final secs = math.max(gap.inMilliseconds / 1000, 0.5);
    if (jump / secs > 60) {
      _fromLat = _toLat = lat;
      _fromLng = _toLng = lng;
      _fromHeading = _toHeading = heading ?? current.heading;
      _start = t;
      return;
    }

    // Sideways GPS error makes a bus slide from lane to lane. Along the direction of travel
    // the new point is taken as it is; sideways, only part of the change is taken each time,
    // so the bus holds a steady line. Real turns still follow, because the heading turns too.
    final h = moving ? (heading ?? current.heading) : null;
    if (h != null && _toLat != null) {
      final rad = h * math.pi / 180;
      final cosLat = math.cos(_toLat! * math.pi / 180);
      final dn = (lat - _toLat!) * 111320;
      final de = (lng - _toLng!) * 111320 * cosLat;
      final along = dn * math.cos(rad) + de * math.sin(rad);
      final side = -dn * math.sin(rad) + de * math.cos(rad);
      final keptSide = side * sideways;
      final fn = along * math.cos(rad) - keptSide * math.sin(rad);
      final fe = along * math.sin(rad) + keptSide * math.cos(rad);
      lat = _toLat! + fn / 111320;
      lng = _toLng! + fe / (111320 * cosLat);
    }

    _fromLat = current.lat;
    _fromLng = current.lng;
    _toLat = lat;
    _toLng = lng;
    _fromHeading = current.heading;
    _toHeading = moving ? (heading ?? _bearing(current.lat, current.lng, lat, lng, current.heading)) : current.heading;
    _start = t;
    _glide = Duration(milliseconds: gap.inMilliseconds.clamp(800, 3500));
  }

  void _freezeAt(MotionPoint p, DateTime t) {
    _fromLat = _toLat = p.lat;
    _fromLng = _toLng = p.lng;
    _fromHeading = _toHeading = p.heading;
    _start = t;
  }

  /// Where to draw the vehicle at [now]; null before the first update.
  MotionPoint? at(DateTime now) {
    final start = _start;
    if (start == null || _toLat == null) return null;
    final elapsed = now.difference(start).inMilliseconds;
    final total = math.max(_glide.inMilliseconds, 1);
    final f = (elapsed / total).clamp(0.0, 1.0);
    // Ease out a little at the start of each glide so direction changes do not look sharp.
    final e = f < 1 ? 1 - math.pow(1 - f, 1.6).toDouble() : 1.0;

    var lat = _fromLat! + (_toLat! - _fromLat!) * e;
    var lng = _fromLng! + (_toLng! - _fromLng!) * e;
    final heading = _turn(_fromHeading, _toHeading, math.min(1, f * 1.5));

    // Late update: keep moving along the heading for a short while.
    if (elapsed > total && _speed >= 1.0 && heading != null) {
      final extra = math.min(elapsed - total, coast.inMilliseconds) / 1000;
      final metres = _speed * extra;
      final rad = heading * math.pi / 180;
      lat += metres * math.cos(rad) / 111320;
      lng += metres * math.sin(rad) / (111320 * math.cos(lat * math.pi / 180));
    }
    return MotionPoint(lat, lng, heading);
  }

  /// True while the vehicle is gliding or coasting, so the map needs redrawing.
  bool isMoving(DateTime now) {
    final start = _start;
    if (start == null) return false;
    final elapsed = now.difference(start);
    if (elapsed < _glide) return true;
    return _speed >= 1.0 && elapsed < _glide + coast;
  }

  static double? _turn(double? from, double? to, num f) {
    if (to == null) return from;
    if (from == null) return to;
    final diff = ((to - from + 540) % 360) - 180;
    return (from + diff * f + 360) % 360;
  }

  static double? _bearing(double lat1, double lng1, double lat2, double lng2, double? fallback) {
    if (distanceMetres(lat1, lng1, lat2, lng2) < 3) return fallback;
    double rad(double d) => d * math.pi / 180;
    final y = math.sin(rad(lng2 - lng1)) * math.cos(rad(lat2));
    final x = math.cos(rad(lat1)) * math.sin(rad(lat2)) - math.sin(rad(lat1)) * math.cos(rad(lat2)) * math.cos(rad(lng2 - lng1));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }
}
