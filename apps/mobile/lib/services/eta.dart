import 'dart:math' as math;

/// Straight-line distance in metres between two points (haversine).
double distanceMetres(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Rough arrival estimate in whole minutes.
///
/// Roads are longer than a straight line, so the distance is stretched by 1.3.
/// While the bus moves faster than about 11 km/h its own smoothed speed is used;
/// when it is stopped we assume an average city bus speed of 18 km/h.
int etaMinutes({required double straightMetres, double? speedMps}) {
  final road = straightMetres * 1.3;
  final speed = (speedMps != null && speedMps > 3) ? speedMps : 5.0;
  return math.max(1, (road / speed / 60).round());
}

/// Keeps a smoothed speed so the ETA does not jump on every GPS update.
class SpeedSmoother {
  double? _value;

  double? add(double? speedMps) {
    if (speedMps == null) return _value;
    _value = _value == null ? speedMps : _value! * 0.7 + speedMps * 0.3;
    return _value;
  }
}
