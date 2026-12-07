import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
