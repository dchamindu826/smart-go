import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/buses_api.dart';
import '../services/eta.dart';
import '../services/live_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Live map: follows one bus from the tracking server and estimates when it reaches you.
class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => LiveScreenState();
}

class LiveScreenState extends State<LiveScreen> {
  static const _colombo = LatLng(6.8721, 79.8890); // Nugegoda, until we know better

  LiveService? _service;
  final _map = MapController();
  final _busField = TextEditingController(text: AppConfig.defaultBusId);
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
      if (mounted && id == _busField.text.trim()) setState(() => _busOffline = true);
    });
    service.connect();
    service.watch(_busField.text);
    _service = service;
    _bus = null;
    _centredOnce = false;
    _loadLiveBuses();
  }

  Future<void> _loadLiveBuses() async {
    final service = _service;
    if (service == null) return;
    final list = await fetchLiveBuses(service.serverUrl);
    if (mounted) setState(() => _liveBuses = list);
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
    setState(() {
      _busOffline = false;
      _bus = pos;
      _smoothSpeed = _speed.add(pos.speed);
    });
    final point = LatLng(pos.lat, pos.lng);
    if (!_centredOnce) {
      _centredOnce = true;
      _map.move(point, 16);
    }
  }

  /// Called by the Home tab when the user taps a bus.
  void follow(String busId) {
    _busField.text = busId;
    _track();
  }

  void _track() {
    FocusScope.of(context).unfocus();
    setState(() {
      _bus = null;
      _busOffline = false;
      _centredOnce = false;
    });
    _service?.watch(_busField.text);
  }

  @override
  void dispose() {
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
      if (bus != null)
        Marker(
          point: LatLng(bus.lat, bus.lng),
          width: 64,
          height: 64,
          child: _BusMarker(heading: bus.heading, lightsOn: dark),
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
                          avatar: const Icon(Icons.directions_bus_rounded, size: 18, color: Colors.white),
                          label: Text(b.busId,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          backgroundColor: b.busId == _busField.text.trim() ? Brand.navy : Brand.blue,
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
            bottom: 104,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.cardStrong,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8))],
              ),
              child: bus == null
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
                        RouteBadge(_busField.text),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.t('arrivesIn'), style: TextStyle(fontSize: 14, color: p.ink2)),
                            Text(eta ?? '—', style: headingStyle('en', size: 28, color: p.brandText)),
                          ]),
                        ),
                        Chip2('${s.t('live')} · ${ago ?? 0} ${s.t('secondsAgo')}', color: Brand.ok),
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

/// Bus seen from above, turned to its heading. In dark mode it shows headlights.
class _BusMarker extends StatelessWidget {
  const _BusMarker({required this.heading, required this.lightsOn});

  final double? heading;
  final bool lightsOn;

  @override
  Widget build(BuildContext context) {
    final angle = (heading ?? 0) * math.pi / 180;
    return Transform.rotate(
      angle: angle,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        if (lightsOn)
          Positioned(
            top: -14,
            child: Container(
              width: 40,
              height: 26,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.bottomCenter,
                  radius: 1,
                  colors: [const Color(0xFFFFEEAA).withValues(alpha: 0.85), const Color(0x00FFEEAA)],
                ),
              ),
            ),
          ),
        Container(
          width: 26,
          height: 50,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF9E1A12), Color(0xFFE5392B), Color(0xFF9E1A12)]),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 3))],
          ),
          child: Column(children: [
            Container(
              margin: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              height: 9,
              decoration: BoxDecoration(color: const Color(0xFFA9DBFF), borderRadius: BorderRadius.circular(3)),
            ),
          ]),
        ),
      ]),
    );
  }
}
