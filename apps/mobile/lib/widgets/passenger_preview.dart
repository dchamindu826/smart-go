import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../config.dart';
import '../services/live_service.dart';
import '../services/vehicle_motion.dart';
import '../theme.dart';
import 'vehicle_marker.dart';

/// Small live map in bus mode showing this bus exactly as passengers get it from the server,
/// so one phone can test sharing (or a pretend drive) without a second phone.
class PassengerPreview extends StatefulWidget {
  const PassengerPreview({super.key, required this.serverUrl, required this.busId});

  final String serverUrl;
  final String busId;

  @override
  State<PassengerPreview> createState() => _PassengerPreviewState();
}

class _PassengerPreviewState extends State<PassengerPreview> with SingleTickerProviderStateMixin {
  late final LiveService _live = LiveService(serverUrl: widget.serverUrl);
  StreamSubscription<BusPosition>? _sub;
  final _map = MapController();
  final _motion = VehicleMotion();
  final _frame = ValueNotifier<int>(0);
  DateTime? _lastAt;
  bool _follow = true;
  Timer? _clock;

  late final Ticker _frames = createTicker((_) {
    _frame.value++;
    final now = DateTime.now();
    final at = _motion.at(now);
    if (_follow && at != null) {
      try {
        _map.move(LatLng(at.lat, at.lng), _map.camera.zoom);
      } catch (_) {
        // Map not on screen yet.
      }
    }
    if (!_motion.isMoving(now)) _frames.stop();
  });

  @override
  void initState() {
    super.initState();
    _sub = _live.positions.listen((pos) {
      if (pos.busId != widget.busId || !mounted) return;
      final first = !_motion.hasPosition;
      _motion.add(pos.lat, pos.lng, speed: pos.speed, heading: pos.heading, accuracy: pos.accuracy);
      setState(() => _lastAt = DateTime.now());
      if (first) {
        try {
          _map.move(LatLng(pos.lat, pos.lng), 16);
        } catch (_) {}
      }
      if (!_frames.isActive) _frames.start();
    });
    _live.connect();
    _live.watch(widget.busId);
    // Refresh "received x s ago".
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _lastAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _frames
      ..stop()
      ..dispose();
    _frame.dispose();
    _sub?.cancel();
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final last = _lastAt;
    final ago = last == null ? null : DateTime.now().difference(last).inSeconds;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Text(s.t('passengerView'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        Text(
          ago == null ? s.t('waitingServer') : s.t('receivedAgo').replaceAll('{s}', '$ago'),
          style: TextStyle(fontSize: 12, color: ago == null || ago > 10 ? Brand.warn : Brand.ok, fontWeight: FontWeight.w600),
        ),
      ]),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 260,
          child: Stack(children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: const LatLng(6.8721, 79.8890),
                initialZoom: 15,
                // Moving the map by hand stops following the bus.
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture && _follow) setState(() => _follow = false);
                },
              ),
              children: [
                ColorFiltered(
                  colorFilter: dark
                      // Same night map as the Live tab.
                      ? const ColorFilter.matrix(<double>[
                          -0.55, -0.35, -0.1, 0, 230, //
                          -0.35, -0.55, -0.1, 0, 230,
                          -0.35, -0.35, -0.3, 0, 240,
                          0, 0, 0, 1, 0,
                        ])
                      : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                  child: TileLayer(urlTemplate: AppConfig.tileUrl, userAgentPackageName: AppConfig.packageName),
                ),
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
                        child: VehicleMarker(heading: at.heading, lightsOn: dark, label: widget.busId),
                      ),
                    ]);
                  },
                ),
              ],
            ),
            if (!_follow)
              Positioned(
                right: 10,
                bottom: 10,
                child: FloatingActionButton.small(
                  heroTag: null,
                  tooltip: s.t('followBus'),
                  backgroundColor: p.cardStrong,
                  onPressed: () {
                    setState(() => _follow = true);
                    final at = _motion.at(DateTime.now());
                    if (at != null) _map.move(LatLng(at.lat, at.lng), _map.camera.zoom);
                  },
                  child: Icon(Icons.my_location_rounded, color: p.brandText),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }
}
