import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../services/my_location.dart';
import '../services/trips.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/waving_flag.dart';
import 'search_screen.dart';
import 'shell.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _train = false;

  /// Nearest halt and nearest railway station to the phone, from GPS.
  Place? _halt;
  Place? _station;
  double? _haltMetres;
  bool _locating = true;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _locate();
    _search.addListener(() => setState(() {}));
    _searchFocus.addListener(() => setState(() {}));
    // Refresh the place and the "in x min" times every minute.
    _refresh = Timer.periodic(const Duration(minutes: 1), (_) => _locate());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final pos = await MyLocation.get();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (pos == null) return;
      final (halt, metres) = nearestPlace(pos.latitude, pos.longitude);
      final (station, _) = nearestPlace(pos.latitude, pos.longitude, stationOnly: true);
      _halt = halt;
      _haltMetres = metres;
      _station = station;
    });
  }

  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// Results show under the search box while it is focused or has text.
  bool get _searching => _searchFocus.hasFocus || _search.text.trim().isNotEmpty;

  void _closeSearch() {
    _search.clear();
    _searchFocus.unfocus();
  }

  void _onPick(SearchPick pick) {
    final nav = ShellNav.of(context);
    _closeSearch();
    switch (pick) {
      case PickBus(:final number):
        nav.open(1, busId: number);
      case PickTimetable(:final from, :final to, :final mode):
        nav.open(2, timetable: (from, to, mode));
    }
  }

  void _fill(String text) {
    _search.text = text;
    _search.selection = TextSelection.collapsed(offset: text.length);
  }

  Widget _whereCard(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);
    final place = _train ? _station : _halt;
    final String title;
    if (place != null) {
      title = _train ? '${place.name.of(si)} ${s.t('stationWord')}' : place.name.of(si);
    } else {
      title = s.t(_locating ? 'locating' : 'locationOff');
    }
    final far = !_train && (_haltMetres ?? 0) > 3000;
    return SoftCard(
      onTap: _locate,
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: (_train ? Brand.purple : Brand.cyan).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(_train ? Icons.train_rounded : Icons.place_outlined, color: _train ? p.trainText : p.brandText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t(far ? 'nearestHalt' : 'youAreAt'), style: TextStyle(fontSize: 14, color: p.ink2)),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (place != null)
              Text(districtById(place.district).name.of(si), style: TextStyle(fontSize: 12, color: p.ink3)),
          ]),
        ),
        Icon(Icons.my_location_rounded, color: p.ink3, size: 20),
      ]),
    );
  }

  List<Widget> _nextList(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);
    final place = _train ? _station : _halt;
    if (place == null) return const [];
    final now = TimeOfDay.now();
    final nowMin = now.hour * 60 + now.minute;
    final trips = findTrips(
      from: Where.place(place.id),
      mode: _train ? TripMode.train : TripMode.bus,
      after: nowMin,
      limit: 4,
    );
    if (trips.isEmpty) {
      return [
        SoftCard(
          child: Text(s.t('noTripsNow'), style: TextStyle(color: p.ink2)),
        ),
      ];
    }
    final accent = _train ? p.trainText : p.brandText;
    return [
      for (final trip in trips)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SoftCard(
            onTap: () {
              if (trip.isTrain) {
                ShellNav.of(context).open(2, timetable: (Where.place(place.id), null, TripMode.train));
              } else {
                ShellNav.of(context).open(1, busId: trip.code);
              }
            },
            child: Row(children: [
              trip.isTrain
                  ? const RouteBadge('', train: true, width: 52, height: 46)
                  : RouteBadge(trip.code),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    trip.isTrain ? trip.serviceName!.of(si) : trip.towards.name.of(si),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    trip.isTrain
                        ? '${s.towards(trip.towards.name.of(si))} · ${clock(trip.leaves)}'
                        : '${trip.operator!.of(si)} · ${clock(trip.leaves)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: p.ink2),
                  ),
                ]),
              ),
              Column(children: [
                Text('${trip.leaves - nowMin}', style: headingStyle('en', size: 22, color: accent)),
                Text(si ? 'මිනි.' : 'min', style: TextStyle(fontSize: 13, color: p.ink2)),
              ]),
            ]),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const WavingFlag(width: 48),
            const SizedBox(width: 10),
            Text('Smart Go', style: headingStyle('en', size: 18, color: Colors.white)),
            const Spacer(),
            IconButton(
              tooltip: s.t('darkMode'),
              onPressed: () => app.setDark(!app.dark),
              icon: Icon(app.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.white),
            ),
            const LangToggle(),
          ],
        ),
        const SizedBox(height: 10),
        Text(s.t('greeting'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16)),
        Text(s.t('whereTo'), style: headingStyle(s.lang, size: 24, color: Colors.white)),
        const SizedBox(height: 12),
        // Smart search: results show right below, on this screen.
        Material(
          color: p.cardStrong,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 54,
            child: Row(children: [
              const SizedBox(width: 16),
              Icon(Icons.search_rounded, color: p.brandText),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(color: p.ink, fontSize: 16),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    hintText: s.t('search'),
                    hintStyle: TextStyle(color: p.ink3),
                  ),
                ),
              ),
              if (_searching)
                IconButton(
                  tooltip: s.t('clear'),
                  onPressed: _closeSearch,
                  icon: Icon(Icons.close_rounded, color: p.ink3),
                )
              else
                const SizedBox(width: 12),
            ]),
          ),
        ),
      ],
    );

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
      children: [
        SoftCard(
          border: const Color(0xFFF2D3E3),
          onTap: () => ShellNav.of(context).open(2),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(gradient: Brand.trainGradient, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.alt_route_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('planTrip'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(s.t('planSub'), style: TextStyle(fontSize: 14, color: p.ink2)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Brand.purple),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, icon: const Icon(Icons.directions_bus_rounded), label: Text(s.t('bus'))),
            ButtonSegment(value: true, icon: const Icon(Icons.train_rounded), label: Text(s.t('train'))),
          ],
          selected: {_train},
          onSelectionChanged: (v) => setState(() => _train = v.first),
          style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(48))),
        ),
        const SizedBox(height: 14),
        _whereCard(context),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: Text(s.t(_train ? 'trainsHere' : 'nextHere'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () {
              final place = _train ? _station : _halt;
              ShellNav.of(context).open(2,
                  timetable: (Where.place((place ?? placeById('nugegoda')).id), null, _train ? TripMode.train : TripMode.bus));
            },
            child: Text(s.t('seeAll')),
          ),
        ]),
        const SizedBox(height: 6),
        ..._nextList(context),
        const SizedBox(height: 8),
        Center(child: Text(s.t('poweredBy'), style: TextStyle(fontSize: 12, color: p.ink3))),
      ],
    );

    return PopScope(
      // Back closes the search first.
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: CurvedPage(
        headerHeight: 222,
        header: header,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _searching
              ? SearchResultsView(key: const ValueKey('search'), query: _search.text, onPick: _onPick, onFill: _fill)
              : KeyedSubtree(key: const ValueKey('home'), child: body),
        ),
      ),
    );
  }
}
