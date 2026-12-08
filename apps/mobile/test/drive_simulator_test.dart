import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/drive_simulator.dart';
import 'package:smart_go/services/eta.dart';

void main() {
  const halts = [(6.9355, 79.8487), (6.916, 79.864), (6.879, 79.877)];

  test('drives along the route, stops at halts and keeps a bus speed', () {
    final sim = DriveSimulator(halts, halts, random: math.Random(1), noisy: false);
    var stoppedAfterStart = false;
    var maxSpeed = 0.0;
    var moved = 0.0;
    var last = sim.fix();
    for (var i = 0; i < 2400; i++) {
      sim.step(0.5);
      final f = sim.fix();
      moved += distanceMetres(last.lat, last.lng, f.lat, f.lng);
      last = f;
      maxSpeed = math.max(maxSpeed, sim.speed);
      if (i > 100 && sim.speed == 0) stoppedAfterStart = true;
    }
    expect(moved, greaterThan(2000));
    expect(maxSpeed, lessThanOrEqualTo(14.01));
    expect(stoppedAfterStart, isTrue);
  });

  test('every fix stays close to the road when there is no noise', () {
    final sim = DriveSimulator(halts, halts, random: math.Random(2), noisy: false);
    for (var i = 0; i < 1000; i++) {
      sim.step(0.5);
      final f = sim.fix();
      // Between the first and the last halt.
      expect(f.lat, inInclusiveRange(6.879 - 1e-6, 6.9355 + 1e-6));
    }
  });
}
