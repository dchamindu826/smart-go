import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/i18n.dart';
import 'package:smart_go/services/eta.dart';

void main() {
  test('distance between Nugegoda and Kirulapone is about 2.4 km', () {
    final d = distanceMetres(6.8721, 79.8890, 6.8788, 79.8692);
    expect(d, greaterThan(2000));
    expect(d, lessThan(2600));
  });

  test('stopped bus uses the default city speed', () {
    expect(etaMinutes(straightMetres: 3000, speedMps: 0), 13);
  });

  test('moving bus uses its own speed', () {
    expect(etaMinutes(straightMetres: 3000, speedMps: 10), 7);
  });

  test('every English key has a Sinhala translation', () {
    final en = S('en');
    final si = S('si');
    for (final key in ['whereTo', 'navHome', 'locButton', 'unsafe']) {
      expect(si.t(key), isNot(en.t(key)));
    }
  });
}
