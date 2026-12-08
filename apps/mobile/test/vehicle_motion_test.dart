import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/eta.dart';
import 'package:smart_go/services/vehicle_motion.dart';

void main() {
  final t0 = DateTime(2026, 12, 8, 10);

  test('glides between updates instead of jumping', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t0);
    m.add(6.9002, 79.9000, speed: 10, heading: 0, now: t0.add(const Duration(seconds: 2)));
    final half = m.at(t0.add(const Duration(seconds: 3)))!;
    expect(half.lat, greaterThan(6.9000));
    expect(half.lat, lessThan(6.9002));
    final end = m.at(t0.add(const Duration(seconds: 4)))!;
    expect(end.lat, closeTo(6.9002, 1e-6));
  });

  test('keeps moving a little when an update is late, then waits', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t0);
    m.add(6.9002, 79.9000, speed: 10, heading: 0, now: t0.add(const Duration(seconds: 2)));
    final late = m.at(t0.add(const Duration(seconds: 5)))!;
    expect(late.lat, greaterThan(6.9002));
    final later = m.at(t0.add(const Duration(seconds: 30)))!;
    final ahead = distanceMetres(6.9002, 79.9000, later.lat, later.lng);
    expect(ahead, lessThanOrEqualTo(26));
    expect(m.isMoving(t0.add(const Duration(seconds: 30))), isFalse);
  });

  test('ignores GPS wobble while stopped', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 0, now: t0);
    m.add(6.90005, 79.90003, speed: 0, accuracy: 10, now: t0.add(const Duration(seconds: 2)));
    final p = m.at(t0.add(const Duration(seconds: 3)))!;
    expect(p.lat, 6.9000);
    expect(p.lng, 79.9000);
  });

  test('turns the short way round', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 350, now: t0);
    m.add(6.9002, 79.9000, speed: 10, heading: 10, now: t0.add(const Duration(seconds: 2)));
    final mid = m.at(t0.add(const Duration(milliseconds: 2600)))!;
    final h = mid.heading!;
    expect(h > 340 || h < 20, isTrue);
  });

  test('a huge jump moves at once', () {
    final m = VehicleMotion();
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t0);
    m.add(7.2000, 80.6000, speed: 10, heading: 0, now: t0.add(const Duration(seconds: 2)));
    final p = m.at(t0.add(const Duration(seconds: 2)))!;
    expect(p.lat, 7.2000);
  });

  test('sideways GPS jumps are damped so the bus keeps its lane', () {
    final m = VehicleMotion();
    var t = t0;
    m.add(6.9000, 79.9000, speed: 10, heading: 0, now: t);
    var maxSide = 0.0;
    for (var i = 1; i <= 20; i++) {
      t = t.add(const Duration(seconds: 2));
      // Driving north at 10 m/s with the GPS swinging 8 m east and west.
      final side = (i.isOdd ? 8 : -8) / (111320 * 0.9927);
      m.add(6.9000 + i * 20 / 111320, 79.9000 + side, speed: 10, heading: 0, now: t);
      final p = m.at(t.add(const Duration(seconds: 2)))!;
      maxSide = [maxSide, ((p.lng - 79.9000) * 111320 * 0.9927).abs()].reduce((a, b) => a > b ? a : b);
    }
    expect(maxSide, lessThan(4));
  });
}
