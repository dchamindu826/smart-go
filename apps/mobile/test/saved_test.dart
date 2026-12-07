import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/saved.dart';
import 'package:smart_go/services/trips.dart';

void main() {
  test('favourite survives saving and reading back', () {
    const fav = Favourite(Where.place('nugegoda'), Where.district('colombo'));
    final back = Favourite.parse(fav.key)!;
    expect(back.from, fav.from);
    expect(back.to, fav.to);
  });

  test('favourite without a destination', () {
    const fav = Favourite(Where.place('galle'), null);
    expect(Favourite.parse(fav.key)!.to, isNull);
  });

  test('unknown places are dropped', () {
    expect(Favourite.parse('p:nowhere|'), isNull);
    expect(TripAlert.fromJson({'code': '138', 'place': 'nowhere', 'towards': 'pettah', 'leaves': 400}), isNull);
  });

  test('alert from a departure survives JSON', () {
    final trip = findTrips(from: const Where.place('nugegoda'), to: const Where.place('pettah')).first;
    final alert = alertFor(trip);
    final back = TripAlert.fromJson(alert.toJson())!;
    expect(back.id, alert.id);
    expect(back.on, isTrue);
    expect(back.copyWith(on: false).on, isFalse);
  });
}
