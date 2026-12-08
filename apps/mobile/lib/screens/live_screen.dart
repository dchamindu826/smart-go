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
import '../services/vehicle_motion.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/vehicle_marker.dart';

/// Live map: follows one bus from the tracking server and estimates when it reaches you.
class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => LiveScreenState();
}

class LiveScreenState extends State<LiveScreen> with SingleTickerProviderStateMixin {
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

  /// Smooth movement of the bus between GPS updates, redrawn every frame while it moves.
  VehicleMotion _motion = VehicleMotion();
  final _frame = ValueNotifier<int>(0);
  late final Ticker _frames = createTicker((_) {
    _frame.value++;
    if (!_motion.isMoving(DateTime.now())) _frames.stop();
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
      if (mounted && id == _busField.text.trim()) setState(() => _busOffline = true);
    });
    service.connect();
    service.watch(_busField.text);
    _service = service;
    _bus = null;
    _motion = VehicleMotion();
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
    _motion.add(pos.lat, pos.lng, speed: pos.speed, heading: pos.heading, accuracy: pos.accuracy);
    if (!_frames.isActive) _frames.start();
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
      _motion = VehicleMotion();
      _busOffline = false;
      _centredOnce = false;
    });
    _service?.watch(_busField.text);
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
    final busLabel = _busField.text.trim();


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
              // Only this layer redraws every frame while the bus glides.
              if (bus != null)
                ValueListenableBuilder<int>(
                  valueListenable: _frame,
                  builder: (context, _, __) {
                    final at = _motion.at(DateTime.now());
                    if (at == null) return const SizedBox.shrink();
                    return MarkerLayer(markers: [
                      Marker(
                        point: LatLng(at.lat, at.lng),
                        width: vehicleMarkerBox,
                        height: vehicleMarkerBox,
                        child: VehicleMarker(heading: at.heading, lightsOn: dark, label: busLabel),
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
