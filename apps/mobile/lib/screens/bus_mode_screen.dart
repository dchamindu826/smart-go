import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../services/bus_share_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_filled) {
      final app = AppScope.of(context);
      _busId.text = app.lastBusId;
      _key.text = app.busKey;
      _filled = true;
    }
  }

  Future<void> _start() async {
    final app = AppScope.of(context);
    final s = app.s;
    final id = _busId.text.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{1,20}$').hasMatch(id)) {
      setState(() => _error = s.t('busNumber'));
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      setState(() => _error = s.t('locDenied'));
      return;
    }
    await app.setLastBusId(id);
    await app.setBusKey(_key.text);
    final service = BusShareService(
      serverUrl: app.serverUrl,
      busId: id,
      busKey: _key.text.trim(),
      notificationTitle: s.t('appName'),
      notificationText: s.t('bgSharing'),
    );
    _sub = service.changes.listen((_) {
      if (mounted) setState(() {});
    });
    setState(() {
      _service = service;
      _error = null;
    });
    await service.start();
  }

  Future<void> _stop() async {
    final service = _service;
    if (service == null) return;
    await service.stop();
    await _sub?.cancel();
    service.dispose();
    if (mounted) setState(() => _service = null);
  }

  @override
  void dispose() {
    _sub?.cancel();
    final service = _service;
    if (service != null) {
      service.stop().whenComplete(service.dispose);
    }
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
          ]),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            backgroundColor: running ? Brand.bad : Brand.blue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: running ? _stop : _start,
          icon: Icon(running ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text(s.t(running ? 'stop' : 'start'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
