import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/buses_api.dart';
import '../services/smart_search.dart';
import '../services/trips.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// What the user picked in search. The Home tab opens the matching screen.
sealed class SearchPick {
  const SearchPick();
}

class PickBus extends SearchPick {
  const PickBus(this.number);
  final String number;
}

/// Open the timetable for a place, district or trip.
class PickTimetable extends SearchPick {
  const PickTimetable(this.from, {this.to, this.mode = TripMode.all});
  final Where from;
  final Where? to;
  final TripMode mode;
}

/// Full-screen smart search: bus numbers, places, stations and trips like "Nugegoda to Pettah".
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _field = TextEditingController();
  Set<String> _live = const {};
  bool _liveRequested = false;
  SearchResults _results = const SearchResults();

  @override
  void initState() {
    super.initState();
    _field.addListener(_run);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_liveRequested) {
      _liveRequested = true;
      _loadLive(AppScope.of(context).serverUrl);
    }
  }

  Future<void> _loadLive(String serverUrl) async {
    final list = await fetchLiveBuses(serverUrl);
    if (!mounted) return;
    setState(() => _live = {for (final b in list) b.busId});
    _run();
  }

  void _run() => setState(() => _results = smartSearch(_field.text, liveBusIds: _live));

  void _fill(String text) {
    _field.text = text;
    _field.selection = TextSelection.collapsed(offset: text.length);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);
    final r = _results;
    final typed = _field.text.trim().isNotEmpty;

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink3)),
        );

    Widget busTile(String number, String title, String sub) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SoftCard(
            onTap: () => Navigator.of(context).pop(PickBus(number)),
            child: Row(children: [
              RouteBadge(number, width: 52, height: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  if (sub.isNotEmpty)
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.ink2)),
                ]),
              ),
              if (_live.contains(number)) Chip2(s.t('live'), color: Brand.ok),
              Icon(Icons.chevron_right_rounded, color: p.ink3),
            ]),
          ),
        );

    final children = <Widget>[];
    if (!typed) {
      children
        ..add(section(s.t('searchTry')))
        ..add(Wrap(spacing: 8, runSpacing: 8, children: [
          for (final example in si
              ? ['138', 'නුගේගොඩ', 'නුගේගොඩ සිට පිටකොටුව', 'ගාල්ල']
              : ['138', 'Nugegoda', 'Nugegoda to Pettah', 'Galle'])
            ActionChip(label: Text(example), onPressed: () => _fill(example)),
        ]));
    } else {
      if (r.isTrip) {
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
          child: Row(children: [
            Expanded(
              child: Text('${r.from!.name.of(si)} → ${r.to!.name.of(si)}',
                  style: headingStyle(s.lang, size: 18, color: p.brandText)),
            ),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context)
                  .pop(PickTimetable(Where.place(r.from!.id), to: Where.place(r.to!.id))),
              icon: const Icon(Icons.schedule_rounded, size: 18),
              label: Text(s.t('timetable')),
            ),
          ]),
        ));
      }
      if (r.buses.isNotEmpty || r.liveOnly.isNotEmpty) {
        children.add(section(s.t('buses')));
        for (final id in r.liveOnly) {
          children.add(busTile(id, s.t('liveNow'), ''));
        }
        for (final b in r.buses) {
          children.add(busTile(b.number, b.title(si), b.via.map((n) => n.name.of(si)).join(' · ')));
        }
      }
      if (r.trains.isNotEmpty) {
        children.add(section(s.t('trains')));
        for (final l in r.trains) {
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SoftCard(
              onTap: () => Navigator.of(context).pop(PickTimetable(Where.place(l.from.id), mode: TripMode.train)),
              child: Row(children: [
                const RouteBadge('', train: true, width: 52, height: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.name.of(si), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(l.title(si), style: TextStyle(fontSize: 13, color: p.ink2)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: p.ink3),
              ]),
            ),
          ));
        }
      }
      if (r.districts.isNotEmpty) {
        children.add(section(s.t('districts')));
        for (final d in r.districts) {
          children.add(ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(Icons.map_outlined, color: p.brandText),
            title: Text(d.name.of(si), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            subtitle: Text(s.t('districtSub'), style: TextStyle(color: p.ink3)),
            trailing: Icon(Icons.chevron_right_rounded, color: p.ink3),
            onTap: () => Navigator.of(context).pop(PickTimetable(Where.district(d.id))),
          ));
        }
      }
      if (r.places.isNotEmpty) {
        children.add(section(s.t('places')));
        for (final place in r.places) {
          children.add(ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(place.station ? Icons.train_rounded : Icons.place_outlined,
                color: place.station ? p.trainText : p.brandText),
            title: Text(place.name.of(si), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            subtitle: Text(s.t(place.station ? 'stationSub' : 'placeSub'), style: TextStyle(color: p.ink3)),
            trailing: Icon(Icons.chevron_right_rounded, color: p.ink3),
            onTap: () => Navigator.of(context).pop(PickTimetable(Where.place(place.id))),
          ));
        }
      }
      if (r.isEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Column(children: [
            Icon(Icons.search_off_rounded, size: 40, color: p.ink3),
            const SizedBox(height: 8),
            Text(s.t('noResults'), textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
          ]),
        ));
      }
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: TextField(
          controller: _field,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 16, color: p.ink),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: s.t('search'),
            hintStyle: TextStyle(color: p.ink3),
          ),
        ),
        actions: [
          if (typed)
            IconButton(
              tooltip: s.t('clear'),
              onPressed: () => _field.clear(),
              icon: const Icon(Icons.close_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: children,
      ),
    );
  }
}
