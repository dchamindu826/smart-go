import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/location_screen.dart';
import 'screens/shell.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(SmartGoApp(state: state));
}

class SmartGoApp extends StatelessWidget {
  const SmartGoApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Smart Go',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark: false, lang: state.lang),
          darkTheme: buildTheme(dark: true, lang: state.lang),
          themeMode: state.dark ? ThemeMode.dark : ThemeMode.light,
          // Follow the phone's text size, but not so far that screens break.
          // Abhaya Libre draws Sinhala letters smaller than Latin ones at the same size,
          // so Sinhala mode is scaled up to read the same.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final phone = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15).scale(100) / 100;
            final factor = phone * (state.lang == 'si' ? 1.18 : 1.0);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(factor)),
              child: child!,
            );
          },
          // The splash shows the national emblem, then opens the app.
          home: SplashScreen(next: state.onboarded ? const AppShell() : const WelcomeScreen()),
          routes: {
            '/location': (_) => const LocationScreen(),
            '/home': (_) => const AppShell(),
          },
        ),
      ),
    );
  }
}
