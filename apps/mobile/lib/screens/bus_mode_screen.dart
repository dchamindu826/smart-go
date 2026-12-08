import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../services/bus_share_service.dart';
import '../services/drive_simulator.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/passenger_preview.dart';

/// Testing tool: this phone sends its GPS as a bus, like public/bus.html.
class BusModeScreen extends StatefulWidget {
  const BusModeScreen({super.key});

  @override
  State<BusModeScreen> createState() => _BusModeScreenState();
}

class _BusModeScreenState extends State<BusModeScreen> {
  final _busId = TextEditingController();
  final _key = TextEditingController();
  BusShareService? _service;
  StreamSubscription<ShareStatus>? _sub;
  String? _error;
  bool _filled = false;

  /// Testing without travelling: drive a pretend bus along a sample route.
  bool _simulate = false;
  String _simRoute = '138';
  bool _preparing = false;

  /// Refreshes "last sent x s ago" once a second while sharing.
  Timer? _clock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_filled) {
      final app = AppScope.of(context);
      _busId.text = app.lastBusId;
      _key.text = app.busKey;
      _filled = true;
      // Sharing carries on outside this screen: pick it up again when coming back.
      final running = BusShareService.current;
      if (running != null && running.status != ShareStatus.idle) {
        _busId.text = running.busId;
        _simulate = running.simulator != null;
        _attach(running);
      }
    }
  }

  void _attach(BusShareService service) {
    _sub?.cancel();
    _sub = service.changes.listen((_) {
      if (mounted) setState(() {});
    });
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _service = service;
  }

  Future<void> _start() async {
    final app = AppScope.of(context);
    final s = app.s;
    // A pretend drive can run without typing a number: it uses the route number.
    if (_simulate && _busId.text.trim().isEmpty) _busId.text = _simRoute;
    final id = _busId.text.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{1,20}$').hasMatch(id)) {
      setState(() => _error = s.t('busNumber'));
      return;
    }
    // Location permission is needed for a pretend drive too: listening to the GPS keeps the app
    // running with the screen off.
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      setState(() => _error = s.t('locDenied'));
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) await _androidBackgroundSetup();
    if (!mounted) return;

    DriveSimulator? simulator;
    if (_simulate) {
      setState(() => _preparing = true);
      final route = busRoutes.firstWhere((r) => r.number == _simRoute);
      final halts = [for (final st in route.stops) (placeById(st.place).lat, placeById(st.place).lng)];
      final path = await roadPath(halts);
      if (!mounted) return;
      setState(() => _preparing = false);
      simulator = DriveSimulator(path, halts);
    }
    await app.setLastBusId(id);
    await app.setBusKey(_key.text);
    final service = BusShareService(
      serverUrl: app.serverUrl,
      busId: id,
      busKey: _key.text.trim(),
      notificationTitle: s.t('appName'),
      notificationText: s.t('bgSharing'),
      simulator: simulator,
    );
    BusShareService.current = service;
    setState(() {
      _attach(service);
      _error = null;
    });
    await service.start();
  }

  /// Android: allow the "Sharing" notification, and leave Smart Go out of battery saving,
  /// so the phone does not stop sharing when the screen turns off. Asked once each; the
  /// phone remembers the answers.
  Future<void> _androidBackgroundSetup() async {
    try {
      if (await Permission.notification.isDenied) await Permission.notification.request();
      if (await Permission.ignoreBatteryOptimizations.isDenied) {
        if (!mounted) return;
        final s = AppScope.of(context).s;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.t('batteryTitle')),
            content: Text(s.t('batteryBody')),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.t('notNow'))),
              FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(s.t('allow'))),
            ],
          ),
        );
        if (ok == true) await Permission.ignoreBatteryOptimizations.request();
      }
    } catch (_) {
      // Older phones without these settings: carry on.
    }
  }

  Future<void> _stop() async {
    final service = _service;
    if (service == null) return;
    _clock?.cancel();
    await service.stop();
    await _sub?.cancel();
    service.dispose();
    if (mounted) setState(() => _service = null);
  }

  @override
  void dispose() {
    // Leaving this screen does not stop sharing; only the Stop button does.
    _clock?.cancel();
    _sub?.cancel();
    _busId.dispose();
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);
    final service = _service;
    final running = service != null;
    final status = service?.status ?? ShareStatus.idle;

    final (statusText, statusColor) = switch (status) {
      ShareStatus.sharing => (s.t('sharing'), Brand.ok),
      ShareStatus.connecting => (s.t('connecting'), Brand.warn),
      ShareStatus.waitingGps => (s.t('waitingGps'), Brand.warn),
      ShareStatus.reconnecting => (s.t('reconnecting'), Brand.warn),
      ShareStatus.wrongKey => (s.t('wrongKey'), Brand.bad),
      ShareStatus.idle => (s.t('notSharing'), p.ink3),
    };

    final header = Row(children: [
      IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
      ),
      Expanded(child: Text(s.t('busMode'), style: headingStyle(s.lang, size: 24, color: Colors.white))),
      Chip2(s.t('testing'), color: Colors.white),
    ]);

    Widget stat(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 13, color: p.ink3)),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
        );

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        Text(s.t('busModeHelp'), style: TextStyle(fontSize: 15, color: p.ink2)),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.battery_charging_full_rounded, size: 18, color: p.ink3),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('batteryTip'), style: TextStyle(fontSize: 13, color: p.ink3))),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _busId,
          enabled: !running,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            labelText: s.t('busNumber'),
            prefixIcon: const Icon(Icons.directions_bus_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _key,
          enabled: !running,
          obscureText: true,
          decoration: InputDecoration(
            labelText: s.t('busKey'),
            prefixIcon: const Icon(Icons.key_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 8),
        Text('${s.t('serverAddress')}: ${app.serverUrl}', style: TextStyle(fontSize: 12, color: p.ink3)),
        const SizedBox(height: 12),
        // Pretend drive, to check the live map without anyone travelling.
        SoftCard(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
          child: Column(children: [
            SwitchListTile(
              value: _simulate,
              onChanged: running ? null : (v) => setState(() => _simulate = v),
              secondary: const Icon(Icons.route_rounded),
              title: Text(s.t('simulate'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(s.t('simulateSub')),
            ),
            if (_simulate)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(children: [
                  Text(s.t('simRoute'), style: TextStyle(color: p.ink2)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButton<String>(
                      value: _simRoute,
                      isExpanded: true,
                      onChanged: running ? null : (v) => setState(() => _simRoute = v ?? _simRoute),
                      items: [
                        for (final r in busRoutes.where((r) => r.stops.last.minutes <= 120))
                          DropdownMenuItem(value: r.number, child: Text('${r.number} · ${r.title(s.isSi)}', overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Brand.bad, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 16),
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.circle, size: 12, color: statusColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(statusText, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: statusColor)),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              stat(s.t('speed'),
                  service?.speedMps == null ? '—' : '${(service!.speedMps! * 3.6).toStringAsFixed(1)} km/h'),
              stat(s.t('gpsAccuracy'), service?.accuracy == null ? '—' : '± ${service!.accuracy!.round()} m'),
              stat(s.t('updatesSent'), '${service?.sent ?? 0}'),
            ]),
            if (service?.lastSentAt != null) ...[
              const SizedBox(height: 10),
              Text(
                s.t('lastSent').replaceAll('{s}', '${DateTime.now().difference(service!.lastSentAt!).inSeconds}'),
                style: TextStyle(fontSize: 13, color: p.ink2),
              ),
            ],
          ]),
        ),
        if (running) ...[
          const SizedBox(height: 16),
          PassengerPreview(
            key: ValueKey('${app.serverUrl}|${_busId.text.trim()}'),
            serverUrl: app.serverUrl,
            busId: _busId.text.trim(),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            backgroundColor: running ? Brand.bad : Brand.blue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: _preparing ? null : (running ? _stop : _start),
          icon: _preparing
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Icon(running ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text(s.t(running ? 'stop' : (_simulate ? 'startSim' : 'start')),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ],
    );

    return Scaffold(
      body: PopScope(
        canPop: !running,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && running) {
            _stop().then((_) {
              if (context.mounted) Navigator.of(context).pop();
            });
          }
        },
        child: CurvedPage(headerHeight: 64, header: header, body: body),
      ),
    );
  }
}
