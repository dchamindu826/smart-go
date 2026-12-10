import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/buses_api.dart';
import '../services/eta.dart';
import '../services/live_service.dart';
import '../services/train_trail.dart';
import '../services/vehicle_motion.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/vehicle_marker.dart';

/// Live map: every bus sharing its location, as dots when zoomed out and buses when zoomed in.
/// Tap one (or type its number) to follow it and see when it reaches you.
class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => LiveScreenState();
}

class LiveScreenState extends State<LiveScreen> with SingleTickerProviderStateMixin {
  static const _colombo = LatLng(6.8721, 79.8890); // Nugegoda, until we know better

  LiveService? _service;
  final _map = MapController();
  final _busField = TextEditingController();

  /// The bus being followed; null shows every bus without following one.
  String? _selected;
  final _speed = SpeedSmoother();

  StreamSubscription<BusPosition>? _posSub;
  StreamSubscription<LiveStatus>? _statusSub;
  StreamSubscription<String>? _offlineSub;
  StreamSubscription<Position>? _meSub;
  Timer? _ticker;
  Timer? _listTimer;
  List<BusPosition> _liveBuses = const [];
  bool _busOffline = false;

  LiveStatus _status = LiveStatus.connecting;
  BusPosition? _bus;
  double? _smoothSpeed;
  LatLng? _me;
  bool _centredOnce = false;
  bool _centredOnMe = false;

  /// Every live bus, each gliding smoothly between its GPS updates.
  final _fleet = <String, VehicleMotion>{};

  /// Where each train's engine has been drawn, so its coaches follow the track.
  final _trails = <String, TrainTrail>{};

  /// Coaches drawn behind each train engine.
  static const _coaches = 6;

  /// Latest report of every vehicle on the map (bus or train, its label).
  final _info = <String, BusPosition>{};
  final _frame = ValueNotifier<int>(0);
  late final Ticker _frames = createTicker((_) {
    final now = DateTime.now();
    // Record where each train's engine is, for its coaches.
    for (final entry in _fleet.entries) {
      if (!(_info[entry.key]?.train ?? false)) continue;
      final at = entry.value.at(now);
      if (at == null) continue;
      final trail = _trails[entry.key] ??= TrainTrail.behind(at.lat, at.lng, at.heading);
      trail.add(at.lat, at.lng, at.heading);
    }
    _frame.value++;
    if (!_fleet.values.any((m) => m.isMoving(now))) _frames.stop();
  });

  @override
  void initState() {
    super.initState();
    _startMyLocation();
    // Refresh "updated x s ago" once a second.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _bus != null) setState(() {});
    });
    // The list of buses sharing right now.
    _listTimer = Timer.periodic(const Duration(seconds: 8), (_) => _loadLiveBuses());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // (Re)connect when the server address is set or changed in Me → Server address.
    final url = AppScope.of(context).serverUrl;
    if (_service?.serverUrl != url) _connect(url);
  }

  void _connect(String url) {
    _posSub?.cancel();
    _statusSub?.cancel();
    _offlineSub?.cancel();
    _service?.dispose();
    final service = LiveService(serverUrl: url);
    _statusSub = service.status.listen((s) {
      if (mounted) setState(() => _status = s);
    });
    _posSub = service.positions.listen(_onPosition);
    _offlineSub = service.offline.listen((id) {
      if (!mounted) return;
      setState(() {
        _fleet.remove(id);
        _liveBuses = [for (final b in _liveBuses) if (b.busId != id) b];
        if (id == _selected) {
          _busOffline = true;
          _bus = null;
        }
      });
    });
    service.connect();
    service.watchAll();
    _service = service;
    _bus = null;
    _fleet.clear();
    _centredOnce = false;
    _loadLiveBuses();
  }

  Future<void> _loadLiveBuses() async {
    final service = _service;
    if (service == null) return;
    final list = await fetchLiveBuses(service.serverUrl);
    if (!mounted) return;
    setState(() {
      _liveBuses = list;
      // Buses the server no longer counts as live leave the map.
      final live = {for (final b in list) b.busId};
      _fleet.removeWhere((id, _) => !live.contains(id) && id != _selected);
      // Buses the socket has not sent yet (or an older server without 'watch:all') still show.
      for (final b in list) {
        _info[b.busId] = b;
        if (!_fleet.containsKey(b.busId)) {
          _fleet[b.busId] = VehicleMotion()..add(b.lat, b.lng, speed: b.speed, heading: b.heading, accuracy: b.accuracy);
        }
      }
    });
  }

  Future<void> _startMyLocation() async {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
    _meSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
    ).listen((pos) {
      if (!mounted) return;
      final me = LatLng(pos.latitude, pos.longitude);
      setState(() => _me = me);
      // Start the map where the passenger is, until a bus is found.
      if (!_centredOnMe && _bus == null) {
        _centredOnMe = true;
        try {
          _map.move(me, 15);
        } catch (_) {
          // The map is not on screen yet; it will start at the default place.
        }
      }
    });
  }

  void _onPosition(BusPosition pos) {
    if (!mounted) return;
    final isNew = !_fleet.containsKey(pos.busId);
    _info[pos.busId] = pos;
    (_fleet[pos.busId] ??= VehicleMotion())
        .add(pos.lat, pos.lng, speed: pos.speed, heading: pos.heading, accuracy: pos.accuracy);
    if (!_frames.isActive) _frames.start();
    if (isNew && !_liveBuses.any((b) => b.busId == pos.busId)) {
      setState(() => _liveBuses = [..._liveBuses, pos]..sort((a, b) => a.busId.compareTo(b.busId)));
    }
    if (pos.busId != _selected) return;
    setState(() {
      _busOffline = false;
      _bus = pos;
      _smoothSpeed = _speed.add(pos.speed);
    });
    if (!_centredOnce) {
      _centredOnce = true;
      _moveTo(LatLng(pos.lat, pos.lng), 16);
    }
  }

  void _moveTo(LatLng point, double zoom) {
    try {
      _map.move(point, zoom);
    } catch (_) {
      // The map is not on screen yet.
    }
  }

  /// Called by the Home tab when the user taps a bus.
  void follow(String busId) {
    _busField.text = busId;
    _track();
  }

  void _track() {
    FocusScope.of(context).unfocus();
    final id = _busField.text.trim();
    final at = _fleet[id]?.at(DateTime.now());
    setState(() {
      _selected = id.isEmpty ? null : id;
      _bus = _liveBuses.where((b) => b.busId == id).firstOrNull;
      _busOffline = false;
      _smoothSpeed = null;
      _centredOnce = at != null;
    });
    // Zoom in on the bus straight away when it is already on the map.
    if (at != null) _moveTo(LatLng(at.lat, at.lng), 16);
  }

  /// Stop following: show every bus again.
  void _clearSelection() {
    _busField.clear();
    setState(() {
      _selected = null;
      _bus = null;
      _busOffline = false;
    });
  }

  @override
  void dispose() {
    _frames
      ..stop()
      ..dispose();
    _frame.dispose();
    _ticker?.cancel();
    _listTimer?.cancel();
    _posSub?.cancel();
    _statusSub?.cancel();
    _offlineSub?.cancel();
    _meSub?.cancel();
    _service?.dispose();
    _busField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    final bus = _bus;
    final me = _me;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final markers = <Marker>[
      if (me != null)
        Marker(
          point: me,
          width: 28,
          height: 28,
          child: Container(
            decoration: BoxDecoration(
              color: Brand.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [BoxShadow(color: Brand.blue.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 4)],
            ),
          ),
        ),
    ];


    String? eta;
    String? distance;
    if (bus != null && me != null) {
      final d = distanceMetres(bus.lat, bus.lng, me.latitude, me.longitude);
      distance = d >= 1000 ? '${(d / 1000).toStringAsFixed(1)} km' : '${d.round()} m';
      eta = s.minutes(etaMinutes(straightMetres: d, speedMps: _smoothSpeed));
    }
    final kmh = _smoothSpeed == null ? null : (_smoothSpeed! * 3.6).round();
    final ago = bus == null ? null : DateTime.now().difference(bus.ts).inSeconds;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(initialCenter: _colombo, initialZoom: 14),
            children: [
              ColorFiltered(
                colorFilter: dark
                    ? const ColorFilter.matrix(<double>[
                        -0.55, -0.35, -0.1, 0, 230, //
                        -0.35, -0.55, -0.1, 0, 230,
                        -0.35, -0.35, -0.3, 0, 240,
                        0, 0, 0, 1, 0,
                      ])
                    : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                child: TileLayer(urlTemplate: AppConfig.tileUrl, userAgentPackageName: AppConfig.packageName),
              ),
              MarkerLayer(markers: markers),
              // Every live bus. Only this layer redraws every frame while buses glide.
              ValueListenableBuilder<int>(
                valueListenable: _frame,
                builder: (context, _, __) {
                  final now = DateTime.now();
                  // The followed bus is drawn last, on top of the others.
                  final ids = _fleet.keys.toList()
                    ..sort((a, b) => (a == _selected ? 1 : 0) - (b == _selected ? 1 : 0));
                  final zoom = MapCamera.of(context).zoom;
                  return MarkerLayer(markers: [
                    // Train coaches first, so engines and buses draw on top.
                    for (final id in ids)
                      if ((_info[id]?.train ?? false) && zoom >= VehicleMarker.dotBelowZoom)
                        if (_fleet[id]!.at(now) case final at?)
                          for (final car in (_trails[id]?.carsBehind(
                                    _coaches,
                                    vehicleLengthPx(zoom) * metresPerPixel(zoom, at.lat) * 1.04,
                                  ) ??
                                  const <(double, double, double)>[]))
                            Marker(
                              point: LatLng(car.$1, car.$2),
                              width: vehicleMarkerBox,
                              height: vehicleMarkerBox,
                              child: TrainCoachMarker(heading: car.$3, lightsOn: dark),
                            ),
                    for (final id in ids)
                      if (_fleet[id]!.at(now) case final at?)
                        Marker(
                          point: LatLng(at.lat, at.lng),
                          width: vehicleMarkerBox,
                          height: vehicleMarkerBox,
                          child: GestureDetector(
                            onTap: () => follow(id),
                            child: VehicleMarker(
                              heading: at.heading,
                              lightsOn: dark,
                              train: _info[id]?.train ?? false,
                              label: _info[id]?.name ?? id,
                              selected: id == _selected,
                            ),
                          ),
                        ),
                  ]);
                },
              ),
              RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
            ],
          ),
          // Bus number search on top of the map.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Expanded(
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    decoration: BoxDecoration(
                      color: p.cardStrong,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 14)],
                    ),
                    child: Row(children: [
                      Icon(Icons.directions_bus_rounded, color: p.brandText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _busField,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _track(),
                          decoration: InputDecoration(border: InputBorder.none, hintText: s.t('busNumber')),
                          style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Brand.blue, shape: const StadiumBorder()),
                        onPressed: _track,
                        child: Text(s.t('track')),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          // Buses sharing their location right now: tap one to follow it.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: 72),
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (_status != LiveStatus.offline)
                      Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(color: p.cardStrong, borderRadius: BorderRadius.circular(20)),
                      child: Row(children: [
                        const Icon(Icons.circle, size: 9, color: Brand.ok),
                        const SizedBox(width: 6),
                        Text(
                          _liveBuses.isEmpty ? s.t('noLiveBuses') : s.t('liveNow'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.ink2),
                        ),
                      ]),
                    ),
                    for (final b in _liveBuses)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: Icon(b.train ? Icons.train_rounded : Icons.directions_bus_rounded,
                              size: 18, color: Colors.white),
                          // Several demo buses share a route number, so show their own id too.
                          label: Text(b.label == null ? b.busId : '${b.label} · ${b.busId}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          backgroundColor: b.busId == _selected
                              ? Brand.navy
                              : (b.train ? Brand.purple : Brand.blue),
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          onPressed: () => follow(b.busId),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Arrival card above the navigation bar.
          Positioned(
            left: 16,
            right: 16,
            // Above the navigation bar (and the "Sharing as bus" bar when it shows).
            bottom: MediaQuery.of(context).padding.bottom + 12,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.cardStrong,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8))],
              ),
              child: _selected == null && _status == LiveStatus.connected
                  ? Row(children: [
                      Icon(Icons.touch_app_rounded, color: p.brandText),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _fleet.isEmpty ? s.t('noLiveBuses') : s.liveBusesTap(_fleet.length),
                          style: TextStyle(fontSize: 16, color: p.ink2),
                        ),
                      ),
                    ])
                  : bus == null
                  ? Row(children: [
                      if (_status != LiveStatus.offline && !_busOffline)
                        const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      else
                        const Icon(Icons.wifi_off_rounded, color: Brand.bad),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                            _busOffline
                                ? s.t('busOffline')
                                : _status == LiveStatus.offline
                                    ? s.t('offline')
                                    : _status == LiveStatus.connecting
                                        ? s.t('connecting')
                                        : s.t('waiting'),
                            style: TextStyle(fontSize: 16, color: p.ink2),
                          ),
                          if (_status == LiveStatus.offline)
                            Text(AppScope.of(context).serverUrl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: p.ink3)),
                        ]),
                      ),
                      if (_status == LiveStatus.offline)
                        TextButton(
                          onPressed: () => editServerAddress(context),
                          child: Text(s.t('setServer')),
                        ),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        (_info[_selected]?.train ?? false)
                            ? const RouteBadge('', train: true)
                            : RouteBadge(_info[_selected]?.name ?? _selected ?? ''),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.t('arrivesIn'), style: TextStyle(fontSize: 14, color: p.ink2)),
                            Text(eta ?? '—', style: headingStyle('en', size: 28, color: p.brandText)),
                          ]),
                        ),
                        Chip2('${s.t('live')} · ${ago ?? 0} ${s.t('secondsAgo')}', color: Brand.ok),
                        IconButton(
                          tooltip: s.t('showAllBuses'),
                          visualDensity: VisualDensity.compact,
                          onPressed: _clearSelection,
                          icon: Icon(Icons.close_rounded, color: p.ink3),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        _Stat(label: s.t('distance'), value: distance ?? '—'),
                        _Stat(
                          label: s.t('speed'),
                          value: kmh == null ? '—' : (kmh < 3 ? s.t('stopped') : '$kmh km/h'),
                        ),
                      ]),
                    ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 13, color: p.ink3)),
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
