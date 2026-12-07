import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../services/my_location.dart';
import '../services/saved.dart';
import '../services/trips.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/place_picker.dart';
import 'shell.dart';

/// Timetable: every bus and train from a town, station or district, or between two of them.
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => TimetableScreenState();
}

class TimetableScreenState extends State<TimetableScreen> {
  Where _from = const Where.place('nugegoda');
  Where? _to;
  TripMode _mode = TripMode.all;
  bool _fromIsGps = false;

  /// Leaving time picked by the user; null means "now".
  TimeOfDay? _leaving;
  /// The opened departure, as code + leaving time, so it stays open while the list refreshes.
  String? _open;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _useMyLocation(quiet: true);
    // Keep "now" and "in x min" current.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _leaving == null) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  /// Called from search: open the timetable for a place, district or trip.
  void show(Where from, {Where? to, TripMode mode = TripMode.all}) {
    setState(() {
      _from = from;
      _to = to;
      _mode = mode;
      _fromIsGps = false;
      _open = null;
    });
  }

  Future<void> _useMyLocation({bool quiet = false}) async {
    final pos = await MyLocation.get();
    if (!mounted) return;
    if (pos == null) {
      if (!quiet) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppScope.of(context).s.t('locDenied'))));
      }
      return;
    }
    final (place, _) = nearestPlace(pos.latitude, pos.longitude);
    setState(() {
      _from = Where.place(place.id);
      _fromIsGps = true;
      _open = null;
    });
  }

  Future<void> _pick({required bool from}) async {
    final s = AppScope.of(context).s;
    final choice = await showPlacePicker(context, title: s.t(from ? 'pickFrom' : 'pickTo'), allowAnywhere: !from);
    if (!mounted || choice == null) return;
    switch (choice) {
      case ChoseWhere(:final where):
        setState(() {
          if (from) {
            _from = where;
            _fromIsGps = false;
          } else {
            _to = where;
          }
          _open = null;
        });
      case ChoseAnywhere():
        setState(() => _to = null);
      case ChoseMyLocation():
        if (from) {
          await _useMyLocation();
        } else {
          final pos = await MyLocation.get();
          if (!mounted || pos == null) return;
          final (place, _) = nearestPlace(pos.latitude, pos.longitude);
          setState(() => _to = Where.place(place.id));
        }
    }
  }

  void _swap() {
    final to = _to;
    if (to == null) return;
    setState(() {
      _to = _from;
      _from = to;
      _fromIsGps = false;
      _open = null;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _leaving ?? TimeOfDay.now());
    if (!mounted || picked == null) return;
    setState(() {
      _leaving = picked;
      _open = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);
    final now = TimeOfDay.now();
    final nowMin = now.hour * 60 + now.minute;
    final after = _leaving == null ? nowMin : _leaving!.hour * 60 + _leaving!.minute;
    final trips = findTrips(from: _from, to: _to, mode: _mode, after: after);
    final app = AppScope.of(context);
    final fav = Favourite(_from, _to);
    final saved = app.isFavourite(fav);

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(s.t('timetable'), style: headingStyle(s.lang, size: 22, color: Colors.white)),
        const Spacer(),
        const LangToggle(),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: Text(s.t('timetableSub'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 14)),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: Text(
            '${s.t('today')} · ${s.t(DateTime.now().weekday >= DateTime.saturday ? 'weekend' : 'weekday')}',
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    ]);

    final routeCard = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: p.cardStrong,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.line),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Row(children: [
        Column(children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Brand.ok, width: 3)),
          ),
          Container(width: 2, height: 38, color: p.line),
          Icon(Icons.place_rounded, size: 18, color: _to == null ? p.ink3 : Brand.pink),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: Column(children: [
            _field(
              label: s.t('from'),
              value: _from.label(si),
              icon: _from.isDistrict ? Icons.map_outlined : null,
              badge: _fromIsGps ? s.t('nearYou') : null,
              onTap: () => _pick(from: true),
            ),
            Divider(height: 1, color: p.line),
            _field(
              label: s.t('to'),
              value: _to?.label(si),
              placeholder: s.t('anyPlace'),
              icon: (_to?.isDistrict ?? false) ? Icons.map_outlined : null,
              onTap: () => _pick(from: false),
              onClear: _to == null ? null : () => setState(() => _to = null),
            ),
          ]),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: s.t('swap'),
            onPressed: _to == null ? null : _swap,
            icon: const Icon(Icons.swap_vert_rounded),
          ),
          IconButton(
            tooltip: s.t(saved ? 'removeFavourite' : 'saveFavourite'),
            onPressed: () async {
              await app.toggleFavourite(fav);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(s.t(saved ? 'favouriteRemoved' : 'favouriteSaved'))));
            },
            icon: Icon(saved ? Icons.star_rounded : Icons.star_outline_rounded,
                color: saved ? const Color(0xFFF2B01E) : p.ink3),
          ),
        ]),
      ]),
    );

    // How much live data the times are learned from (sample figures until the backend is connected).
    final learnedTrips = 600 + (trips.length * 37 + _from.key.length * 53) % 900;
    final infoCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.cyan.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Brand.cyan.withValues(alpha: 0.25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.auto_awesome_rounded, color: p.brandText, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('learnedTitle'), style: TextStyle(fontWeight: FontWeight.w700, color: p.brandText, fontSize: 14)),
            const SizedBox(height: 2),
            Text(s.learnedFrom(learnedTrips), style: TextStyle(color: p.ink2, fontSize: 13)),
          ]),
        ),
      ]),
    );

    final controls = SegmentedButton<TripMode>(
      segments: [
        ButtonSegment(value: TripMode.all, label: Text(s.t('all'))),
        ButtonSegment(value: TripMode.bus, icon: const Icon(Icons.directions_bus_rounded, size: 18), label: Text(s.t('bus'))),
        ButtonSegment(value: TripMode.train, icon: const Icon(Icons.train_rounded, size: 18), label: Text(s.t('train'))),
      ],
      selected: {_mode},
      showSelectedIcon: false,
      onSelectionChanged: (v) => setState(() {
        _mode = v.first;
        _open = null;
      }),
      style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(44))),
    );

    final timeRow = Row(children: [
      Expanded(
        child: Text(
          '${s.t('nextDepartures')} · ${trips.length}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      ActionChip(
        avatar: Icon(Icons.schedule_rounded, size: 18, color: p.brandText),
        label: Text(_leaving == null ? s.t('leavingNow') : '${s.t('leavingAt')} ${clock(after)}'),
        onPressed: _pickTime,
      ),
      if (_leaving != null)
        IconButton(
          tooltip: s.t('leavingNow'),
          onPressed: () => setState(() => _leaving = null),
          icon: const Icon(Icons.restart_alt_rounded),
        ),
    ]);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
      children: [
        routeCard,
        const SizedBox(height: 14),
        controls,
        const SizedBox(height: 12),
        infoCard,
        const SizedBox(height: 16),
        timeRow,
        const SizedBox(height: 8),
        if (trips.isEmpty)
          _empty(context)
        else
          for (final trip in trips)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TripCard(
                trip: trip,
                isNext: identical(trip, trips.first),
                nowMin: nowMin,
                open: _open == trip.id,
                onTap: () => setState(() => _open = _open == trip.id ? null : trip.id),
              ),
            ),
        const SizedBox(height: 4),
        Center(child: Text(s.t('learned'), style: TextStyle(fontSize: 12, color: p.ink3))),
      ],
    );

    return CurvedPage(headerHeight: 76, header: header, body: body);
  }

  Widget _field({
    required String label,
    required String? value,
    String? placeholder,
    IconData? icon,
    String? badge,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    final p = Palette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 12, color: p.ink3, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Row(children: [
                if (icon != null) ...[Icon(icon, size: 16, color: p.ink2), const SizedBox(width: 4)],
                Flexible(
                  child: Text(
                    value ?? placeholder ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: value == null ? FontWeight.w500 : FontWeight.w700,
                      color: value == null ? p.ink3 : p.ink,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Chip2(badge, color: Brand.ok),
                ],
              ]),
            ]),
          ),
          if (onClear != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: AppScope.of(context).s.t('clear'),
              onPressed: onClear,
              icon: Icon(Icons.close_rounded, size: 18, color: p.ink3),
            ),
        ]),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Icon(Icons.event_busy_rounded, size: 36, color: p.ink3),
        const SizedBox(height: 8),
        Text(s.t('noTrips'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(s.t('noTripsSub'), textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
        if (_to != null || _leaving != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => setState(() {
              _to = null;
              _leaving = null;
            }),
            child: Text(s.t('showAll')),
          ),
        ],
      ]),
    );
  }
}

/// One departure. Tap to see every stop on the way and, for buses, track it live.
class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.trip,
    required this.isNext,
    required this.nowMin,
    required this.open,
    required this.onTap,
  });

  final Trip trip;
  final bool isNext;
  final int nowMin;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final si = s.isSi;
    final p = Palette.of(context);
    final accent = trip.isTrain ? p.trainText : p.brandText;
    final alert = alertFor(trip);
    final hasAlert = app.hasAlert(alert.id);
    final wait = trip.leaves - nowMin;
    final statusColor = trip.usualDelay == 0
        ? Brand.ok
        : trip.usualDelay <= 5
            ? Brand.warn
            : Brand.bad;
    final status = trip.usualDelay == 0
        ? '${s.t('onTime')} · ${trip.onTimePct}%'
        : '${s.t('usually')} ${trip.usualDelay} ${s.t('late')}';
    final headline = trip.isTrain ? trip.serviceName!.of(si) : s.towards(trip.towards.name.of(si));
    final sub = trip.isTrain
        ? '${trip.title.of(si)} · ${s.towards(trip.towards.name.of(si))}'
        : trip.operator!.of(si);

    return Material(
      color: p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: open ? accent : Colors.transparent, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              trip.isTrain
                  ? const RouteBadge('', train: true, width: 48, height: 44)
                  : RouteBadge(trip.code, width: 48, height: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(headline,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.ink2)),
                ]),
              ),
              const SizedBox(width: 8),
              if (wait >= 0 && wait <= 90)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
                  child: Text(wait == 0 ? s.t('now') : s.minutes(wait),
                      style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
            ]),
            const SizedBox(height: 12),
            // Leaves → arrives, in three aligned columns.
            Row(children: [
              _time(context, clock(trip.leaves), trip.board.name.of(si), CrossAxisAlignment.start),
              Expanded(
                child: Column(children: [
                  Text(s.minutes(trip.minutes), style: TextStyle(fontSize: 12, color: p.ink3)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(Icons.circle, size: 7, color: accent),
                    Expanded(child: Container(height: 2, color: accent.withValues(alpha: 0.35))),
                    Icon(Icons.circle, size: 7, color: accent),
                  ]),
                  const SizedBox(height: 2),
                  Text(s.stopsAway(trip.stops.length - 1), style: TextStyle(fontSize: 12, color: p.ink3)),
                ]),
              ),
              _time(context, clock(trip.arrives), trip.alight.name.of(si), CrossAxisAlignment.end),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              if (isNext) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                  child: Text(s.t('next'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(child: Chip2(status, color: statusColor)),
              const Spacer(),
              if (hasAlert) ...[
                Icon(Icons.notifications_active_rounded, size: 18, color: p.brandText),
                const SizedBox(width: 4),
              ],
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.ink3),
            ]),
            if (open) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: p.line),
              const SizedBox(height: 8),
              for (var i = 0; i < trip.stops.length; i++)
                _stopRow(context, trip.stops[i], first: i == 0, last: i == trip.stops.length - 1, accent: accent),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      await app.toggleAlert(alert);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.t(hasAlert ? 'alertRemoved' : 'alertSaved'))));
                    },
                    icon: Icon(hasAlert ? Icons.notifications_off_outlined : Icons.notifications_active_outlined),
                    label: Text(s.t(hasAlert ? 'alertOff' : 'alertMe'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                if (!trip.isTrain) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: Brand.blue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => ShellNav.of(context).open(1, busId: trip.code),
                      icon: const Icon(Icons.map_outlined),
                      label: Text(s.t('trackLive'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _time(BuildContext context, String time, String place, CrossAxisAlignment align) {
    final p = Palette.of(context);
    return SizedBox(
      width: 104,
      child: Column(crossAxisAlignment: align, children: [
        Text(time, style: headingStyle('en', size: 20, color: p.ink)),
        Text(place,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: align == CrossAxisAlignment.end ? TextAlign.right : TextAlign.left,
            style: TextStyle(fontSize: 13, color: p.ink2)),
      ]),
    );
  }

  Widget _stopRow(BuildContext context, (Place, int) stop,
      {required bool first, required bool last, required Color accent}) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    final strong = first || last;
    return SizedBox(
      height: 34,
      child: Row(children: [
        SizedBox(
          width: 52,
          child: Text(clock(stop.$2),
              style: TextStyle(fontSize: 13, fontWeight: strong ? FontWeight.w700 : FontWeight.w500, color: p.ink2)),
        ),
        SizedBox(
          width: 20,
          child: Stack(alignment: Alignment.center, children: [
            Positioned(
              top: first ? 17 : 0,
              bottom: last ? 17 : 0,
              child: Container(width: 2, color: accent.withValues(alpha: 0.35)),
            ),
            Container(
              width: strong ? 12 : 8,
              height: strong ? 12 : 8,
              decoration: BoxDecoration(
                color: strong ? accent : p.card,
                shape: BoxShape.circle,
                border: Border.all(color: accent, width: 2),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(stop.$1.name.of(s.isSi),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
        ),
      ]),
    );
  }
}
