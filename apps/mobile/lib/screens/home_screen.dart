import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/waving_flag.dart';
import 'search_screen.dart';
import 'shell.dart';

/// Sample data until the backend API is connected.
/// Each bus: route number, destination (en, si), side note (en, si), minutes away.
const _buses = [
  ('138', 'Pettah', 'පිටකොටුව', 'Towards Colombo · seats free', 'කොළඹ දෙසට · ආසන තියෙනවා', 4),
  ('120', 'Horana', 'හොරණ', 'Towards Kesbewa · few seats', 'කැස්බෑව දෙසට · ආසන ටිකයි', 9),
  ('176', 'Kotahena', 'කොටහේන', 'Towards Colombo · full', 'කොළඹ දෙසට · පිරිලා', 15),
];

const _trains = [
  ('Office train', 'කාර්යාල දුම්රිය', 'To Maradana · Platform 1', 'මරදානට · වේදිකාව 1', 12, 0),
  ('Kelani Valley train', 'කැලණිවැලි දුම්රිය', 'To Avissawella · Platform 2', 'අවිස්සාවේල්ලට · වේදිකාව 2', 21, 0),
  ('Kelani Valley train', 'කැලණිවැලි දුම්රිය', 'To Maradana · Platform 1', 'මරදානට · වේදිකාව 1', 38, 8),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _train = false;

  Future<void> _openSearch() async {
    final pick = await Navigator.of(context).push<SearchPick>(
      MaterialPageRoute(builder: (_) => const SearchScreen()),
    );
    if (!mounted || pick == null) return;
    final nav = ShellNav.of(context);
    switch (pick) {
      case PickBus(:final number):
        nav.open(1, busId: number);
      case PickTrain(:final lineId):
        nav.open(2, trainLine: lineId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);
    final si = s.isSi;

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const WavingFlag(width: 48),
            const SizedBox(width: 10),
            Text('Smart Go', style: headingStyle('en', size: 18, color: Colors.white)),
            const Spacer(),
            IconButton(
              tooltip: s.t('darkMode'),
              onPressed: () => app.setDark(!app.dark),
              icon: Icon(app.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: Colors.white),
            ),
            const LangToggle(),
          ],
        ),
        const SizedBox(height: 10),
        Text(s.t('greeting'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16)),
        Text(s.t('whereTo'), style: headingStyle(s.lang, size: 24, color: Colors.white)),
        const SizedBox(height: 12),
        // Opens the smart search: bus numbers, places, stations, or "Nugegoda to Pettah".
        Semantics(
          button: true,
          label: s.t('search'),
          child: Material(
            color: p.cardStrong,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _openSearch,
              child: SizedBox(
                height: 54,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(Icons.search_rounded, color: p.brandText),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(s.t('search'),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.ink3, fontSize: 16)),
                    ),
                    const SizedBox(width: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
      children: [
        SoftCard(
          border: const Color(0xFFF2D3E3),
          onTap: _openSearch,
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(gradient: Brand.trainGradient, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.alt_route_rounded, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('planTrip'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(s.t('planSub'), style: TextStyle(fontSize: 14, color: p.ink2)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Brand.purple),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, icon: const Icon(Icons.directions_bus_rounded), label: Text(s.t('bus'))),
            ButtonSegment(value: true, icon: const Icon(Icons.train_rounded), label: Text(s.t('train'))),
          ],
          selected: {_train},
          onSelectionChanged: (v) => setState(() => _train = v.first),
          style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(48))),
        ),
        const SizedBox(height: 14),
        SoftCard(
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: (_train ? Brand.purple : Brand.cyan).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.place_outlined, color: _train ? p.trainText : p.brandText),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('youAreAt'), style: TextStyle(fontSize: 14, color: p.ink2)),
                Text(
                  _train ? (si ? 'නුගේගොඩ දුම්රියපොළ' : 'Nugegoda station') : (si ? 'නුගේගොඩ හන්දිය' : 'Nugegoda Junction'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: Text(s.t(_train ? 'trainsHere' : 'nextHere'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          const Icon(Icons.circle, size: 9, color: Brand.ok),
          const SizedBox(width: 6),
          Text(s.t('live'), style: TextStyle(fontSize: 13, color: p.ink2)),
        ]),
        const SizedBox(height: 10),
        if (!_train)
          for (final b in _buses)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                onTap: () => ShellNav.of(context).open(1, busId: b.$1),
                child: Row(children: [
                  RouteBadge(b.$1),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(si ? b.$3 : b.$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(si ? b.$5 : b.$4, style: TextStyle(fontSize: 14, color: p.ink2)),
                    ]),
                  ),
                  Column(children: [
                    Text('${b.$6}', style: headingStyle('en', size: 22, color: p.brandText)),
                    Text(si ? 'මිනි.' : 'min', style: TextStyle(fontSize: 13, color: p.ink2)),
                  ]),
                ]),
              ),
            )
        else
          for (final tr in _trains)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                child: Row(children: [
                  const RouteBadge('', train: true, width: 52, height: 46),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(si ? tr.$2 : tr.$1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(si ? tr.$4 : tr.$3, style: TextStyle(fontSize: 14, color: p.ink2)),
                      const SizedBox(height: 4),
                      Chip2(
                        tr.$6 == 0 ? s.t('onTime') : '${tr.$6} ${s.t('late')}',
                        color: tr.$6 == 0 ? Brand.ok : Brand.warn,
                      ),
                    ]),
                  ),
                  Column(children: [
                    Text('${tr.$5}', style: headingStyle('en', size: 22, color: p.trainText)),
                    Text(si ? 'මිනි.' : 'min', style: TextStyle(fontSize: 13, color: p.ink2)),
                  ]),
                ]),
              ),
            ),
        const SizedBox(height: 8),
        Center(child: Text(s.t('poweredBy'), style: TextStyle(fontSize: 12, color: p.ink3))),
      ],
    );

    return CurvedPage(headerHeight: 222, header: header, body: body);
  }
}
