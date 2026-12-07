import 'package:flutter_test/flutter_test.dart';
import 'package:smart_go/app_state.dart';

void main() {
  test('night follows Sri Lanka time, whatever the phone time zone', () {
    // 13:00 UTC is 18:30 in Sri Lanka: night.
    expect(AppState.isNightInSriLanka(DateTime.utc(2026, 12, 7, 13, 0)), isTrue);
    // 06:00 UTC is 11:30 in Sri Lanka: day.
    expect(AppState.isNightInSriLanka(DateTime.utc(2026, 12, 7, 6, 0)), isFalse);
    // 00:15 UTC is 05:45 in Sri Lanka: still night.
    expect(AppState.isNightInSriLanka(DateTime.utc(2026, 12, 7, 0, 15)), isTrue);
    // 00:30 UTC is 06:00 in Sri Lanka: morning.
    expect(AppState.isNightInSriLanka(DateTime.utc(2026, 12, 7, 0, 30)), isFalse);
  });
}
