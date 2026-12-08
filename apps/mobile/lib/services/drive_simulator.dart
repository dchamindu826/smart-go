import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'eta.dart';

/// One simulated GPS reading.
class SimFix {
  const SimFix(this.lat, this.lng, this.speed, this.heading, this.accuracy);

  final double lat;
  final double lng;

  /// m/s
  final double speed;

  /// Degrees, or -1 while standing still.
  final double heading;

  /// Metres.
  final double accuracy;
}

/// Drives a pretend bus along a road, like a real one: speeds up, slows in traffic,
/// stops at halts, turns back at the end. Used by bus mode's "Simulate a drive"
/// and matches tools/simulate-bus.js on the server side.
class DriveSimulator {
  DriveSimulator(List<(double, double)> path, List<(double, double)> halts, {math.Random? random, this.noisy = true})
      : _rand = random ?? math.Random() {
    _forward = _Route(path, halts);
    _backward = _Route(path.reversed.toList(), halts.reversed.toList());
    _route = _forward;
  }

  final math.Random _rand;

  /// Adds GPS noise, the odd bad fix, like a real phone.
  final bool noisy;

  late final _Route _forward;
  late final _Route _backward;
  late _Route _route;

  double _s = 0; // metres along the route
  double _v = 0; // m/s
  double _cruise = 11;
  double _dwell = 6;
  double _traffic = 0;
  int _nextHalt = 1;

  double get speed => _v;
  double get length => _forward.total;

  /// Moves the bus on by [dt] seconds.
  void step(double dt) {
    if (_dwell > 0) {
      _dwell -= dt;
      _v = 0;
      return;
    }
    if (_traffic > 0) {
      _traffic -= dt;
    } else if (_rand.nextDouble() < 0.008 * dt) {
      _traffic = 10 + _rand.nextDouble() * 20;
    }
    if (_rand.nextDouble() < 0.02 * dt) _cruise = 8 + _rand.nextDouble() * 6; // about 30 to 50 km/h

    final haltAt = _nextHalt < _route.haltsAt.length ? _route.haltsAt[_nextHalt] : _route.total;
    final toHalt = haltAt - _s;
    final brake = _v * _v / (2 * 1.4) + 4;
    var target = _traffic > 0 ? 2.5 : _cruise;
    if (toHalt < brake + 2) target = 0;
    _v = target > _v ? math.min(target, _v + 1.0 * dt) : math.max(target, _v - 1.6 * dt);
    _s += _v * dt;

    if (toHalt <= 3 || (_v < 0.3 && toHalt < 25)) {
      _s = math.min(haltAt, _route.total);
      _v = 0;
      _dwell = 12 + _rand.nextDouble() * 18;
      _nextHalt += 1;
      if (_nextHalt >= _route.haltsAt.length) {
        _route = identical(_route, _forward) ? _backward : _forward;
        _s = 0;
        _nextHalt = 1;
        _dwell = 25;
      }
    }
  }

  /// The GPS reading a phone on this bus would give now.
  SimFix fix() {
    final (lat, lng, heading) = _route.pointAt(_s);
    var accuracy = 5 + _rand.nextDouble() * 6;
    var noise = noisy ? 3.5 : 0.0;
    if (noisy && _rand.nextDouble() < 0.03) {
      accuracy = 45 + _rand.nextDouble() * 30;
      noise = 35;
    }
    final dn = _gauss() * noise;
    final de = _gauss() * noise;
    return SimFix(
      lat + dn / 111320,
      lng + de / (111320 * math.cos(lat * math.pi / 180)),
      _v,
      _v > 1 ? heading : -1,
      accuracy,
    );
  }

  double _gauss() =>
      math.sqrt(-2 * math.log(1 - _rand.nextDouble())) * math.cos(2 * math.pi * _rand.nextDouble());
}

class _Route {
  _Route(this.path, List<(double, double)> halts) {
    dist = [0];
    for (var i = 1; i < path.length; i++) {
      dist.add(dist[i - 1] + distanceMetres(path[i - 1].$1, path[i - 1].$2, path[i].$1, path[i].$2));
    }
    haltsAt = [
      for (final h in halts)
        () {
          var best = 0;
          var bestD = double.infinity;
          for (var i = 0; i < path.length; i++) {
            final d = distanceMetres(path[i].$1, path[i].$2, h.$1, h.$2);
            if (d < bestD) {
              bestD = d;
              best = i;
            }
          }
          return dist[best];
        }(),
    ];
  }

  final List<(double, double)> path;
  late final List<double> dist;
  late final List<double> haltsAt;

  double get total => dist.last;

  (double, double, double) pointAt(double s) {
    var i = 1;
    while (i < dist.length - 1 && dist[i] < s) {
      i++;
    }
    final span = dist[i] - dist[i - 1];
    final f = span <= 0 ? 1.0 : ((s - dist[i - 1]) / span).clamp(0.0, 1.0);
    final a = path[i - 1];
    final b = path[i];
    return (a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f, _bearing(a, b));
  }

  static double _bearing((double, double) a, (double, double) b) {
    double rad(double d) => d * math.pi / 180;
    final y = math.sin(rad(b.$2 - a.$2)) * math.cos(rad(b.$1));
    final x = math.cos(rad(a.$1)) * math.sin(rad(b.$1)) - math.sin(rad(a.$1)) * math.cos(rad(b.$1)) * math.cos(rad(b.$2 - a.$2));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }
}

/// Road path through the halts from the public OSRM demo server; straight lines if it cannot be reached.
Future<List<(double, double)>> roadPath(List<(double, double)> halts) async {
  final coords = halts.map((h) => '${h.$2},${h.$1}').join(';');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(
      Uri.parse('https://router.project-osrm.org/route/v1/driving/$coords?overview=full&geometries=geojson'),
    );
    request.headers.set(HttpHeaders.userAgentHeader, 'smart-go-simulator');
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return halts;
    final data = jsonDecode(await response.transform(utf8.decoder).join());
    final line = data['routes'][0]['geometry']['coordinates'] as List;
    final path = [for (final c in line) ((c[1] as num).toDouble(), (c[0] as num).toDouble())];
    return path.length >= 2 ? path : halts;
  } catch (_) {
    return halts;
  } finally {
    client.close(force: true);
  }
}
