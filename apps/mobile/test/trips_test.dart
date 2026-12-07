import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/trips.dart';

void main() {
  test('Nugegoda to Pettah finds bus 138 going the right way', () {
    final trips = findTrips(from: const Where.place('nugegoda'), to: const Where.place('pettah'), mode: TripMode.bus);
    expect(trips, isNotEmpty);
    final t = trips.firstWhere((t) => t.code == '138');
    expect(t.board.id, 'nugegoda');
    expect(t.alight.id, 'pettah');
    expect(t.arrives, greaterThan(t.leaves));
    expect(t.towards.id, 'pettah');
  });

  test('trips are sorted and start after the given time', () {
    final trips = findTrips(from: const Where.place('nugegoda'), after: toMinutes('14:00'));
    expect(trips, isNotEmpty);
    for (var i = 1; i < trips.length; i++) {
      expect(trips[i].leaves, greaterThanOrEqualTo(trips[i - 1].leaves));
    }
    expect(trips.first.leaves, greaterThanOrEqualTo(toMinutes('14:00')));
  });

  test('a whole district works as From', () {
    final trips = findTrips(from: const Where.district('galle'), mode: TripMode.train);
    expect(trips.map((t) => t.code), contains('coast'));
  });

  test('district to district: Colombo to Kandy has bus 1 and the main line', () {
    final trips = findTrips(from: const Where.district('colombo'), to: const Where.district('kandy'), limit: 200);
    expect(trips.map((t) => t.code), containsAll(['1', 'main']));
  });

  test('no trips from a terminus in the direction that ends there', () {
    final trips = findTrips(from: const Where.place('kottawa'), to: const Where.place('maharagama'), mode: TripMode.bus);
    expect(trips.every((t) => t.towards.id != 'kottawa'), isTrue);
  });

  test('nearest place to a point in Nugegoda is Nugegoda', () {
    final (place, metres) = nearestPlace(6.8725, 79.8893);
    expect(place.id, 'nugegoda');
    expect(metres, lessThan(200));
  });

  test('clock wraps and pads', () {
    expect(clock(5 * 60 + 7), '05:07');
    expect(clock(24 * 60 + 30), '00:30');
  });
}
