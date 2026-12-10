import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/eta.dart';
import 'package:smart_go/services/train_trail.dart';

void main() {
  test('coaches follow the path the engine took, one car-length apart', () {
    final trail = TrainTrail();
    // Engine went north, then turned east.
    for (var i = 0; i <= 10; i++) {
      trail.add(6.9 + i * 10 / 111320, 79.9);
    }
    for (var i = 1; i <= 10; i++) {
      trail.add(6.9 + 100 / 111320, 79.9 + i * 10 / (111320 * 0.9928));
    }
    final cars = trail.carsBehind(4, 30);
    expect(cars, hasLength(4));
    // First cars are on the eastward part, heading east; later ones on the northward part.
    expect(cars[0].$3, closeTo(90, 2));
    expect(cars[3].$3, closeTo(0, 2));
    // Each car is 30 m (along the track) behind the one before.
    final d01 = distanceMetres(cars[0].$1, cars[0].$2, cars[1].$1, cars[1].$2);
    expect(d01, closeTo(30, 1));
  });

  test('a new trail behind a train shows coaches at once', () {
    final trail = TrainTrail.behind(6.9, 79.9, 0);
    trail.add(6.9, 79.9);
    final cars = trail.carsBehind(6, 22);
    expect(cars, hasLength(6));
    expect(cars.every((c) => c.$1 < 6.9), isTrue);
  });

  test('a position corrected backwards does not pile the coaches up', () {
    final trail = TrainTrail();
    for (var i = 0; i <= 20; i++) {
      trail.add(6.9 + i * 10 / 111320, 79.9);
    }
    // Pulled back 30 m, then on again.
    trail.add(6.9 + 170 / 111320, 79.9);
    for (var i = 18; i <= 24; i++) {
      trail.add(6.9 + i * 10 / 111320, 79.9);
    }
    final cars = trail.carsBehind(5, 30);
    expect(cars, hasLength(5));
    for (var i = 0; i < cars.length; i++) {
      expect(cars[i].$3, closeTo(0, 1));
      if (i > 0) {
        expect(distanceMetres(cars[i - 1].$1, cars[i - 1].$2, cars[i].$1, cars[i].$2), closeTo(30, 1));
      }
    }
  });

  test('a train that turns round gets its coaches on the new side', () {
    final trail = TrainTrail.behind(6.9, 79.9, 0);
    trail.add(6.9, 79.9, 0);
    // Now heading south.
    for (var i = 1; i <= 3; i++) {
      trail.add(6.9 - i * 10 / 111320, 79.9, 180);
    }
    final cars = trail.carsBehind(6, 22);
    expect(cars, hasLength(6));
    expect(cars.every((c) => c.$1 > 6.9 - 30 / 111320), isTrue);
    expect(cars.every((c) => (c.$3 - 180).abs() < 1), isTrue);
  });

  test('metres per pixel halves with each zoom level', () {
    expect(metresPerPixel(15, 0) / metresPerPixel(16, 0), closeTo(2, 1e-9));
  });
}
