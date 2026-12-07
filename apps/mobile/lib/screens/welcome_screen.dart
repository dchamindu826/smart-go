import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// Step 1 of onboarding: choose Sinhala or English.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);

    Widget option(String id, String title, String sub) {
      final on = app.lang == id;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: on ? Brand.cyan.withValues(alpha: 0.10) : p.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: on ? Brand.blue : p.line, width: on ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => app.setLang(id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                        Text(sub, style: TextStyle(fontSize: 14, color: p.ink2)),
                      ],
                    ),
                  ),
                  Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: on ? Brand.blue : p.ink3),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ඔබේ භාෂාව තෝරන්න', style: headingStyle('si', size: 22)),
              Text('Choose your language', style: TextStyle(color: p.ink2, fontSize: 15)),
              const SizedBox(height: 16),
              Container(
                height: 220,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(gradient: Brand.busGradient, borderRadius: BorderRadius.circular(28)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ආයුබෝවන්', style: headingStyle('si', size: 28, color: Colors.white)),
                    Text('Welcome', style: headingStyle('en', size: 18, color: Colors.white)),
                    const Spacer(),
                    const Align(
                      alignment: Alignment.bottomRight,
                      child: Icon(Icons.directions_bus_rounded, size: 84, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              option('si', 'සිංහල', 'Sinhala'),
              option('en', 'English', 'ඉංග්‍රීසි'),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: Brand.blue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => Navigator.of(context).pushNamed('/location'),
                child: Text('${s.t('continue')}  →', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 8),
              Text(s.t('poweredBy'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.ink3)),
            ],
          ),
        ),
      ),
    );
  }
}
