import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'i18n.dart';
import 'services/saved.dart';

/// App-wide settings: language, theme and whether onboarding is done.
class AppState extends ChangeNotifier {
  AppState._(this._prefs) {
    _night = isNightInSriLanka();
    // In "auto" the theme follows Sri Lanka time: check every minute for dusk and dawn.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final night = isNightInSriLanka();
      if (night != _night) {
        _night = night;
        if (themeMode == 'auto') notifyListeners();
      }
    });
  }

  late bool _night;
  Timer? _clock;

  /// Night in Sri Lanka (Asia/Colombo, UTC+5:30), from 6 pm to 6 am, whatever the phone's time zone.
  static bool isNightInSriLanka([DateTime? at]) {
    final lk = (at ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
    return lk.hour >= 18 || lk.hour < 6;
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  final SharedPreferences _prefs;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppState._(prefs);
  }

  String get lang => _prefs.getString('lang') ?? 'si';
  /// 'auto' (dark at night, Sri Lanka time), 'light' or 'dark'.
  String get themeMode {
    final saved = _prefs.getString('theme');
    if (saved == 'auto' || saved == 'light' || saved == 'dark') return saved!;
    final old = _prefs.getBool('dark');
    return old == null ? 'auto' : (old ? 'dark' : 'light');
  }

  /// Dark screens and map. Bus and train lights are on whenever this is true.
  bool get dark => switch (themeMode) {
        'dark' => true,
        'light' => false,
        _ => isNightInSriLanka(),
      };
  bool get onboarded => _prefs.getBool('onboarded') ?? false;

  S get s => S(lang);

  /// Live server address. Can be changed in the app (Me → Server address),
  /// so a new tunnel link does not need a new build.
  String get serverUrl {
    final saved = (_prefs.getString('serverUrl') ?? '').trim();
    return saved.isEmpty ? AppConfig.serverUrl : saved;
  }

  /// Key a phone must send to act as a bus, if the server asks for one.
  String get busKey => _prefs.getString('busKey') ?? '';

  /// Last bus number used in "Share as bus".
  String get lastBusId => _prefs.getString('lastBusId') ?? AppConfig.defaultBusId;

  Future<void> setServerUrl(String value) async {
    var url = value.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.isNotEmpty && !url.startsWith('http')) url = 'https://$url';
    await _prefs.setString('serverUrl', url);
    notifyListeners();
  }

  Future<void> setBusKey(String value) async {
    await _prefs.setString('busKey', value.trim());
    notifyListeners();
  }

  Future<void> setLastBusId(String value) async {
    await _prefs.setString('lastBusId', value.trim());
  }

  Future<void> setLang(String value) async {
    await _prefs.setString('lang', value);
    notifyListeners();
  }

  Future<void> setDark(bool value) => setThemeMode(value ? 'dark' : 'light');

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString('theme', mode);
    notifyListeners();
  }

  late final SavedStore _saved = SavedStore(_prefs);

  /// Saved trips (Me → Favourite trips).
  List<Favourite> get favourites => _saved.favourites;

  bool isFavourite(Favourite f) => favourites.any((x) => x.key == f.key);

  /// Adds the trip, or removes it when it is already saved.
  Future<void> toggleFavourite(Favourite f) async {
    final list = favourites;
    final i = list.indexWhere((x) => x.key == f.key);
    if (i >= 0) {
      list.removeAt(i);
    } else {
      list.insert(0, f);
    }
    await _saved.setFavourites(list);
    notifyListeners();
  }

  /// Departure reminders (Me → My alerts).
  List<TripAlert> get alerts => _saved.alerts;

  bool hasAlert(String id) => alerts.any((a) => a.id == id);

  /// Adds the alert, or removes it when it already exists.
  Future<void> toggleAlert(TripAlert alert) async {
    final list = alerts;
    final i = list.indexWhere((a) => a.id == alert.id);
    if (i >= 0) {
      list.removeAt(i);
    } else {
      list.insert(0, alert);
    }
    await _saved.setAlerts(list);
    notifyListeners();
  }

  Future<void> setAlertOn(String id, bool on) async {
    await _saved.setAlerts([for (final a in alerts) a.id == id ? a.copyWith(on: on) : a]);
    notifyListeners();
  }

  Future<void> removeAlert(String id) async {
    await _saved.setAlerts([for (final a in alerts) if (a.id != id) a]);
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }
}

/// Gives every widget below it access to [AppState].
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }
}
