import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'i18n.dart';

/// App-wide settings: language, theme and whether onboarding is done.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppState._(prefs);
  }

  String get lang => _prefs.getString('lang') ?? 'si';
  bool get dark => _prefs.getBool('dark') ?? false;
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

  Future<void> setDark(bool value) async {
    await _prefs.setBool('dark', value);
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
