import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/eta.dart';
import 'package:smart_go/services/vehicle_motion.dart';

void main() {
  final t0 = DateTime(2026, 12, 10, 10);
  const delay = VehicleMotion.delay;

  // Driving north at 10 m/s with an update every 2 s.
  VehicleMotion driveNorth(int updates, {Duration gap = const Duration(seconds: 2)}) {
    final m = VehicleMotion();
    for (var i = 0; i < updates; i++) {
      m.add(6.9000 + i * 20 / 111320, 79.9000, speed: 10, heading: 0, now: t0.add(gap * i));
    }
    return m;
  }

  test('moves at an even pace: no stop between updates', () {
    final m = driveNorth(6);
    var last = m.at(t0.add(delay))!.lat;
    // From the first update to the last one, step 100 ms at a time.
    for (var ms = 100; ms <= 10000; ms += 100) {
      final now = t0.add(delay).add(Duration(milliseconds: ms));
      final lat = m.at(now)!.lat;
      final metres = (lat - last) * 111320;
      expect(metres, greaterThan(0.5), reason: 'stalled at $ms ms');
      expect(metres, lessThan(1.5), reason: 'jumped at $ms ms');
      last = lat;
    }
  });

  test('late updates do not make it pause when they arrive within the delay', () {
    final m = VehicleMotion();
    // Updates 1.2 s, 2.8 s, 1.5 s, 2.5 s apart.
    var t = t0;
    var lat = 6.9000;
    for (final gapMs in [0, 1200, 2800, 1500, 2500]) {
      t = t.add(Duration(milliseconds: gapMs));
      lat += gapMs / 1000 * 10 / 111320;
      m.add(lat, 79.9000, speed: 10, heading: 0, now: t);
    }
    var prev = m.at(t0.add(delay))!.lat;
    for (var ms = 200; ms <= 8000; ms += 200) {
      final p = m.at(t0.add(delay).add(Duration(milliseconds: ms)))!.lat;
      expect(p, greaterThan(prev), reason: 'stalled at $ms ms');
      prev = p;
    }
  });

  test('keeps going a little when updates stop, then waits', () {
    final m = driveNorth(3);
    final lastLat = 6.9000 + 2 * 20 / 111320;
    final afterLast = t0.add(const Duration(seconds: 4)).add(delay);
    expect(m.at(afterLast.add(const Duration(seconds: 1)))!.lat, greaterThan(lastLat));
    final later = m.at(afterLast.add(const Duration(seconds: 30)))!;
    expect(distanceMetres(lastLat, 79.9000, later.lat, later.lng), lessThanOrEqualTo(26));
    expect(m.isMoving(afterLast.add(const Duration(seconds: 30))), isFalse);
  });

  test('ignores GPS wobble while stopped', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 0, now: t0);
    m.add(6.90005, 79.90003, speed: 0, accuracy: 10, now: t0.add(const Duration(seconds: 2)));
    final p = m.at(t0.add(const Duration(seconds: 2)).add(delay))!;
    expect(p.lat, 6.9000);
    expect(p.lng, 79.9000);
  });

  test('turns the short way round', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 350, now: t0);
    m.add(6.9002, 79.9000, speed: 10, heading: 10, now: t0.add(const Duration(seconds: 2)));
    final h = m.at(t0.add(const Duration(seconds: 1)).add(delay))!.heading!;
    expect(h > 340 || h < 20, isTrue);
  });

  test('a huge jump shows at once', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t0);
    m.add(7.2000, 80.6000, speed: 10, heading: 0, now: t0.add(const Duration(seconds: 2)));
    expect(m.at(t0.add(const Duration(seconds: 2)))!.lat, 7.2000);
  });

  test('sideways GPS jumps are damped so the bus keeps its lane', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t0);
    var maxSide = 0.0;
    for (var i = 1; i <= 20; i++) {
      final side = (i.isOdd ? 8 : -8) / (111320 * 0.9927);
      m.add(6.9000 + i * 20 / 111320, 79.9000 + side, speed: 10, heading: 0, now: t0.add(Duration(seconds: 2 * i)));
    }
    for (var ms = 0; ms <= 40000; ms += 250) {
      final p = m.at(t0.add(delay).add(Duration(milliseconds: ms)))!;
      final side = ((p.lng - 79.9000) * 111320 * 0.9927).abs();
      if (side > maxSide) maxSide = side;
    }
    expect(maxSide, lessThan(4));
  });
}
