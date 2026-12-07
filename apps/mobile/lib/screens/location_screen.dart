import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../theme.dart';

/// Step 2 of onboarding: location is required to use the app.
class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  bool _busy = false;
  bool _denied = false;

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) {
        await Geolocator.openLocationSettings();
        setState(() => _denied = true);
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final ok = permission == LocationPermission.always || permission == LocationPermission.whileInUse;
      if (!ok) {
        setState(() => _denied = true);
        return;
      }
      if (!mounted) return;
      final app = AppScope.of(context);
      await app.finishOnboarding();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    Widget point(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_rounded, color: Brand.ok, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(color: p.ink2, fontSize: 15))),
          ]),
        );

    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 180,
                decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(24)),
                child: const Center(child: Icon(Icons.my_location_rounded, size: 72, color: Brand.blue)),
              ),
              const SizedBox(height: 20),
              Text(s.t('locTitle'), style: headingStyle(s.lang, size: 24)),
              const SizedBox(height: 8),
              Text(s.t('locBody'), style: TextStyle(color: p.ink2, fontSize: 16, height: 1.45)),
              const SizedBox(height: 14),
              point(s.t('locPoint1')),
              point(s.t('locPoint2')),
              if (_denied) ...[
                const SizedBox(height: 8),
                Text(s.t('locDenied'), style: const TextStyle(color: Brand.bad, fontWeight: FontWeight.w600)),
                TextButton(onPressed: Geolocator.openAppSettings, child: Text(s.t('openSettings'))),
              ],
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: Brand.blue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: _busy ? null : _turnOn,
                icon: const Icon(Icons.location_on_rounded),
                label: Text(s.t('locButton'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
