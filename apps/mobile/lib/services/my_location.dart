import 'package:geolocator/geolocator.dart';

/// The phone's position, shared by Home and Timetable so the GPS is asked only once in a while.
class MyLocation {
  static Position? _last;
  static DateTime? _at;

  /// Last known position if it is recent, otherwise a fresh fix. Null when location is off.
  static Future<Position?> get() async {
    final at = _at;
    if (_last != null && at != null && DateTime.now().difference(at) < const Duration(minutes: 2)) return _last;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return _last;
      _last = pos;
      _at = DateTime.now();
      return pos;
    } catch (_) {
      return _last;
    }
  }
}
