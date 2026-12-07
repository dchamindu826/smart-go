import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/trips.dart';
import '../theme.dart';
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
        bottomNavigationBar: _BottomNav(
          index: _tab,
          items: items,
          onTap: (i) => setState(() => _tab = i),
        ),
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
