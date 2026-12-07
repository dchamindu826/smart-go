import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/services/smart_search.dart';

void main() {
  test('bus number finds the route first', () {
    final r = smartSearch('138');
    expect(r.buses.first.number, '138');
  });

  test('part of a number finds routes that start with it', () {
    final r = smartSearch('12');
    expect(r.buses.map((b) => b.number), containsAll(['120', '122']));
  });

  test('place name finds the place and the buses through it', () {
    final r = smartSearch('nuge');
    expect(r.places.first.name.en, 'Nugegoda');
    expect(r.buses.map((b) => b.number), contains('138'));
    expect(r.trains.map((t) => t.id), contains('kv'));
  });

  test('small typo still finds the place', () {
    final r = smartSearch('nugegda');
    expect(r.places.first.name.en, 'Nugegoda');
  });

  test('Sinhala place name works', () {
    final r = smartSearch('මහරගම');
    expect(r.places.first.name.en, 'Maharagama');
    expect(r.buses.map((b) => b.number), contains('138'));
  });

  test('"A to B" finds buses that go between both', () {
    final r = smartSearch('nugegoda to pettah');
    expect(r.isTrip, isTrue);
    expect(r.from!.name.en, 'Nugegoda');
    expect(r.to!.name.en, 'Pettah');
    expect(r.buses.map((b) => b.number), contains('138'));
    expect(r.buses.map((b) => b.number), isNot(contains('100')));
  });

  test('Sinhala trip query works', () {
    final r = smartSearch('නුගේගොඩ සිට පිටකොටුව දක්වා');
    expect(r.isTrip, isTrue);
    expect(r.buses.map((b) => b.number), contains('138'));
  });

  test('every word must match', () {
    final r = smartSearch('138 galle');
    expect(r.buses, isEmpty);
  });

  test('live bus that is not in the list is still found', () {
    final r = smartSearch('99', liveBusIds: {'999'});
    expect(r.liveOnly, ['999']);
  });

  test('district name finds the district', () {
    final r = smartSearch('gampaha');
    expect(r.districts.map((d) => d.id), contains('gampaha'));
  });

  test('nothing typed gives nothing', () {
    expect(smartSearch('  ').isEmpty, isTrue);
  });
}
