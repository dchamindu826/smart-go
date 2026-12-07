import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/sample_data.dart';
import 'trips.dart';

/// A saved trip, e.g. Home → Work, shown under Me → Favourite trips.
class Favourite {
  const Favourite(this.from, this.to);

  final Where from;
  final Where? to;

  String get key => '${from.key}|${to?.key ?? ''}';

  static Favourite? parse(String text) {
    final parts = text.split('|');
    final from = Where.parse(parts.first);
    if (from == null) return null;
    return Favourite(from, parts.length > 1 ? Where.parse(parts[1]) : null);
  }

  String title(bool si, String anyPlace) => '${from.label(si)} → ${to?.label(si) ?? anyPlace}';
}

/// A reminder for one daily departure: "138 to Pettah leaves Nugegoda at 07:20".
class TripAlert {
  const TripAlert({
    required this.code,
    required this.train,
    required this.place,
    required this.towards,
    required this.leaves,
    this.on = true,
  });

  final String code;
  final bool train;
  final String place;
  final String towards;

  /// Minutes after midnight.
  final int leaves;
  final bool on;

  /// Remind this many minutes before the departure.
  static const before = 10;

  String get id => '$code-$place-$towards-$leaves';

  TripAlert copyWith({bool? on}) =>
      TripAlert(code: code, train: train, place: place, towards: towards, leaves: leaves, on: on ?? this.on);

  Map<String, Object> toJson() =>
      {'code': code, 'train': train, 'place': place, 'towards': towards, 'leaves': leaves, 'on': on};

  static TripAlert? fromJson(Object? json) {
    if (json is! Map) return null;
    final place = json['place'];
    final towards = json['towards'];
    if (place is! String || towards is! String) return null;
    if (!places.any((p) => p.id == place) || !places.any((p) => p.id == towards)) return null;
    final leaves = json['leaves'];
    final code = json['code'];
    if (leaves is! int || code is! String) return null;
    return TripAlert(
      code: code,
      train: json['train'] == true,
      place: place,
      towards: towards,
      leaves: leaves,
      on: json['on'] != false,
    );
  }

  /// Display name: bus number, or the train line name.
  String label(bool si) {
    if (!train) return code;
    for (final l in trainLines) {
      if (l.id == code) return l.name.of(si);
    }
    return code;
  }
}

/// Reads and writes favourites and alerts on the phone.
class SavedStore {
  SavedStore(this._prefs);

  final SharedPreferences _prefs;

  List<Favourite> get favourites => (_prefs.getStringList('favourites') ?? const <String>[])
      .map(Favourite.parse)
      .whereType<Favourite>()
      .toList();

  Future<void> setFavourites(List<Favourite> list) =>
      _prefs.setStringList('favourites', [for (final f in list) f.key]);

  List<TripAlert> get alerts {
    final raw = _prefs.getString('alerts');
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list.map(TripAlert.fromJson).whereType<TripAlert>().toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> setAlerts(List<TripAlert> list) =>
      _prefs.setString('alerts', jsonEncode([for (final a in list) a.toJson()]));
}

/// Turns a departure into an alert.
TripAlert alertFor(Trip trip) => TripAlert(
      code: trip.code,
      train: trip.isTrain,
      place: trip.board.id,
      towards: trip.towards.id,
      leaves: trip.leaves % (24 * 60),
    );
