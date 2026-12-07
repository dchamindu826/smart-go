import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../data/sample_data.dart';
import '../services/saved.dart';
import '../services/trips.dart';
import '../widgets/place_picker.dart';
import 'bus_mode_screen.dart';
import 'shell.dart';

/// Guest profile with settings. Phone + OTP sign-in comes with the backend API.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);

    final header = Row(children: [
      Text(s.t('me'), style: headingStyle(s.lang, size: 22, color: Colors.white)),
      const Spacer(),
      const LangToggle(),
    ]);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
      children: [
        // Turns this phone into a live bus, like /bus.html: give it to someone on a bus to test.
        Material(
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(gradient: Brand.busGradient),
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BusModeScreen())),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.share_location_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.t('shareAsBus'),
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(s.t('shareAsBusSub'),
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Brand.cyan.withValues(alpha: 0.14),
                child: Icon(Icons.person_outline_rounded, color: p.brandText),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(s.t('guest'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            Text(s.t('guestSub'), style: TextStyle(color: p.ink2, fontSize: 14)),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: Brand.blue,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('comingSoon')))),
              icon: const Icon(Icons.phone_iphone_rounded),
              label: Text(s.t('createAccount')),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        const _FavouritesCard(),
        const SizedBox(height: 14),
        const _AlertsCard(),
        const SizedBox(height: 14),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: Text(s.t('language')),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'si', label: Text('සිං')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {app.lang},
                showSelectedIcon: false,
                onSelectionChanged: (v) => app.setLang(v.first),
              ),
            ),
            Divider(height: 1, color: p.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                const Icon(Icons.dark_mode_outlined),
                const SizedBox(width: 16),
                Expanded(child: Text(s.t('darkMode'), style: const TextStyle(fontSize: 16))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'auto', icon: const Icon(Icons.schedule_rounded, size: 18), label: Text(s.t('themeAuto'))),
                  ButtonSegment(value: 'light', icon: const Icon(Icons.light_mode_outlined, size: 18), label: Text(s.t('themeLight'))),
                  ButtonSegment(value: 'dark', icon: const Icon(Icons.dark_mode_outlined, size: 18), label: Text(s.t('themeDark'))),
                ],
                selected: {app.themeMode},
                showSelectedIcon: false,
                onSelectionChanged: (v) => app.setThemeMode(v.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(s.t('themeAutoSub'), style: TextStyle(fontSize: 12, color: p.ink3)),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(s.t('testing'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink3)),
        ),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: Text(s.t('serverAddress')),
              subtitle: Text(app.serverUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => editServerAddress(context),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        Center(child: Text(s.t('poweredBy'), style: TextStyle(fontSize: 12, color: p.ink3))),
      ],
    );

    return CurvedPage(headerHeight: 70, header: header, body: body);
  }
}

/// Title row of a card: icon, title and a small button on the right.
class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.icon, required this.iconColor, required this.title, required this.action});

  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      child: Row(children: [
        Icon(icon, color: iconColor, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        action,
      ]),
    );
  }
}

int _nowMinutes() {
  final now = TimeOfDay.now();
  return now.hour * 60 + now.minute;
}

/// Saved trips with the next bus or train for each. Tap one to open its timetable.
class _FavouritesCard extends StatelessWidget {
  const _FavouritesCard();

  Future<void> _add(BuildContext context) async {
    final app = AppScope.of(context);
    final s = app.s;
    final from = await showPlacePicker(context, title: s.t('pickFrom'));
    if (from is! ChoseWhere || !context.mounted) return;
    final to = await showPlacePicker(context, title: s.t('pickTo'), allowAnywhere: true);
    if (to == null || !context.mounted) return;
    final fav = Favourite(from.where, to is ChoseWhere ? to.where : null);
    if (!app.isFavourite(fav)) await app.toggleFavourite(fav);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final si = s.isSi;
    final p = Palette.of(context);
    final list = app.favourites;
    final now = _nowMinutes();

    return SoftCard(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardTitle(
          icon: Icons.star_rounded,
          iconColor: const Color(0xFFF2B01E),
          title: s.t('favourites'),
          action: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Brand.blue, visualDensity: VisualDensity.compact),
            onPressed: () => _add(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(s.t('add')),
          ),
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(s.t('noFavourites'), style: TextStyle(color: p.ink2, fontSize: 14)),
          ),
        for (final fav in list) ...[
          Divider(height: 1, color: p.line),
          Builder(builder: (context) {
            final next = findTrips(from: fav.from, to: fav.to, after: now, limit: 1);
            final trip = next.isEmpty ? null : next.first;
            return ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              leading: trip == null
                  ? const RouteBadge('—', width: 48, height: 42)
                  : trip.isTrain
                      ? const RouteBadge('', train: true, width: 48, height: 42)
                      : RouteBadge(trip.code, width: 48, height: 42),
              title: Text(fav.title(si, s.t('anyPlace')),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                trip == null ? s.t('noTripsNow') : '${s.t('nextIn')} ${s.minutes(trip.leaves - now)} · ${clock(trip.leaves)}',
                style: TextStyle(color: trip == null ? p.ink3 : Brand.ok, fontWeight: FontWeight.w600, fontSize: 13),
              ),
              trailing: IconButton(
                tooltip: s.t('removeFavourite'),
                onPressed: () => app.toggleFavourite(fav),
                icon: const Icon(Icons.star_rounded, color: Color(0xFFF2B01E)),
              ),
              onTap: () => ShellNav.of(context).open(2, timetable: (fav.from, fav.to, TripMode.all)),
            );
          }),
        ],
      ]),
    );
  }
}

/// Departure reminders. Add one from a departure in the Timetable ("Alert me").
class _AlertsCard extends StatelessWidget {
  const _AlertsCard();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final si = s.isSi;
    final p = Palette.of(context);
    final list = app.alerts;

    return SoftCard(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _CardTitle(
          icon: Icons.notifications_none_rounded,
          iconColor: p.ink,
          title: s.t('myAlerts'),
          action: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () {
              ShellNav.of(context).open(2);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('alertHow'))));
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(s.t('newAlert')),
          ),
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(s.t('noAlerts'), style: TextStyle(color: p.ink2, fontSize: 14)),
          ),
        for (final a in list) ...[
          Divider(height: 1, color: p.line),
          Dismissible(
            key: ValueKey(a.id),
            direction: DismissDirection.endToStart,
            background: Container(
              color: Brand.bad,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
            ),
            onDismissed: (_) => app.removeAlert(a.id),
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              leading: a.train
                  ? const RouteBadge('', train: true, width: 48, height: 42)
                  : RouteBadge(a.code, width: 48, height: 42),
              title: Text('${a.label(si)} · ${s.towards(placeById(a.towards).name.of(si))}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${placeById(a.place).name.of(si)} · ${clock(a.leaves)} · ${s.t('remindBefore')}',
                maxLines: 2,
                style: TextStyle(color: p.ink2, fontSize: 13),
              ),
              trailing: Switch(value: a.on, onChanged: (on) => app.setAlertOn(a.id, on)),
            ),
          ),
        ],
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Text(s.t('alertsNote'), style: TextStyle(color: p.ink3, fontSize: 12)),
          ),
      ]),
    );
  }
}
