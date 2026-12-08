import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../services/bus_share_service.dart';
import '../services/saved.dart';
import '../services/trips.dart';
import '../theme.dart';
import 'bus_mode_screen.dart';
import 'home_screen.dart';
import 'live_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';
import 'timetable_screen.dart';

/// Lets any screen switch tabs, e.g. Home opens the Live tab for one bus.
class ShellNav extends InheritedWidget {
  const ShellNav({super.key, required this.open, required super.child});

  final void Function(int tab, {String? busId, (Where, Where?, TripMode)? timetable}) open;

  static ShellNav of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellNav>()!;

  @override
  bool updateShouldNotify(ShellNav oldWidget) => false;
}

/// Main app: five tabs with the glass navigation bar docked at the bottom.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  final _liveKey = GlobalKey<LiveScreenState>();
  final _timetableKey = GlobalKey<TimetableScreenState>();
  Timer? _alertTimer;

  /// Alerts already shown, with the day, so each one shows once a day.
  final _shown = <String>{};

  @override
  void initState() {
    super.initState();
    _alertTimer = Timer.periodic(const Duration(seconds: 20), (_) => _checkAlerts());
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    super.dispose();
  }

  /// Shows a reminder in the app when a saved departure is [TripAlert.before] minutes away.
  void _checkAlerts() {
    if (!mounted) return;
    final app = AppScope.of(context);
    final s = app.s;
    final si = s.isSi;
    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    for (final a in app.alerts) {
      if (!a.on) continue;
      final wait = (a.leaves - nowMin) % (24 * 60);
      if (wait > TripAlert.before) continue;
      final key = '${a.id}-${now.year}-${now.month}-${now.day}';
      if (!_shown.add(key)) continue;
      final where = placeById(a.place).name.of(si);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 12),
        behavior: SnackBarBehavior.floating,
        content: Text('${a.label(si)} · ${s.towards(placeById(a.towards).name.of(si))}\n'
            '$where ${clock(a.leaves)} · ${s.minutes(wait)}'),
        action: a.train
            ? null
            : SnackBarAction(label: s.t('track'), onPressed: () => _open(1, busId: a.code)),
      ));
    }
  }

  void _open(int tab, {String? busId, (Where, Where?, TripMode)? timetable}) {
    setState(() => _tab = tab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (busId != null) _liveKey.currentState?.follow(busId);
      if (timetable != null) _timetableKey.currentState?.show(timetable.$1, to: timetable.$2, mode: timetable.$3);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final screens = [
      const HomeScreen(),
      LiveScreen(key: _liveKey),
      TimetableScreen(key: _timetableKey),
      const ReportScreen(),
      const ProfileScreen(),
    ];
    final items = [
      (Icons.home_outlined, s.t('navHome')),
      (Icons.map_outlined, s.t('navLive')),
      (Icons.schedule_rounded, s.t('navTimetable')),
      (Icons.chat_bubble_outline_rounded, s.t('navReport')),
      (Icons.person_outline_rounded, s.t('navMe')),
    ];
    return ShellNav(
      open: _open,
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: screens),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          // While this phone shares a bus, a bar says so on every screen; tap it to open bus mode.
          ValueListenableBuilder<BusShareService?>(
            valueListenable: BusShareService.active,
            builder: (context, sharing, _) =>
                sharing == null ? const SizedBox.shrink() : _SharingBar(busId: sharing.busId),
          ),
          _BottomNav(
          index: _tab,
          items: items,
          onTap: (i) => setState(() => _tab = i),
        ),
        ]),
      ),
    );
  }
}

/// Bottom bar that reaches the bottom edge of the screen, so scrolled content
/// never shows between the bar and the edge of the phone.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.items, required this.onTap});

  final int index;
  final List<(IconData, String)> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const radius = BorderRadius.vertical(top: Radius.circular(26));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 68 + bottomInset,
          padding: EdgeInsets.fromLTRB(8, 6, 8, bottomInset),
          decoration: BoxDecoration(
            color: (dark ? const Color(0xFF161E3F) : Colors.white).withValues(alpha: 0.94),
            borderRadius: radius,
            border: Border.all(color: p.line),
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    label: items[i].$2,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => onTap(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 46,
                            height: 30,
                            decoration: BoxDecoration(
                              color: i == index ? Brand.cyan.withValues(alpha: 0.14) : Colors.transparent,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(items[i].$1, size: 22, color: i == index ? p.brandText : p.ink2),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            items[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                              color: i == index ? p.brandText : p.ink2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Sharing as bus 138" bar shown above the navigation while bus mode runs in the background.
class _SharingBar extends StatelessWidget {
  const _SharingBar({required this.busId});

  final String busId;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: Brand.navy,
        borderRadius: BorderRadius.circular(16),
        elevation: 6,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BusModeScreen())),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              const Icon(Icons.share_location_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${s.t('sharingAs')} $busId',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              Text(s.t('open'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ]),
          ),
        ),
      ),
    );
  }
}
