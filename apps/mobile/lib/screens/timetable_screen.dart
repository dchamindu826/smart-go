import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// One departure: leaves, minutes on the way, operator or train name, on-time %, usual delay.
typedef Departure = (String, int, Name, int, int);

const _ctb = Name('CTB', 'ලංගම');
const _private = Name('Private', 'පුද්ගලික');

/// Sample learned timetables until the backend API is connected.
const Map<String, List<Departure>> _busTimes = {
  '138': [
    ('06:00', 45, _ctb, 92, 0),
    ('06:15', 54, _private, 74, 4),
    ('06:30', 58, _ctb, 70, 6),
    ('06:45', 50, _ctb, 88, 2),
    ('07:00', 67, _private, 61, 9),
    ('07:20', 62, _ctb, 80, 3),
  ],
  '120': [
    ('05:45', 70, _ctb, 86, 2),
    ('06:10', 75, _private, 72, 5),
    ('06:40', 80, _ctb, 78, 4),
    ('07:10', 85, _private, 64, 8),
  ],
  '176': [
    ('06:05', 40, _ctb, 90, 0),
    ('06:35', 44, _ctb, 84, 2),
    ('07:05', 48, _private, 70, 5),
  ],
  '100': [
    ('05:30', 60, _ctb, 88, 1),
    ('05:50', 62, _private, 75, 4),
    ('06:10', 65, _ctb, 82, 3),
    ('06:30', 70, _private, 66, 7),
  ],
};

const Map<String, List<Departure>> _trainTimes = {
  'kv': [
    ('05:20', 115, Name('Office train', 'කාර්යාල දුම්රිය'), 82, 3),
    ('06:45', 120, Name('Slow train', 'සාමාන්‍ය දුම්රිය'), 70, 8),
    ('07:55', 118, Name('Office train', 'කාර්යාල දුම්රිය'), 76, 5),
    ('10:30', 125, Name('Slow train', 'සාමාන්‍ය දුම්රිය'), 88, 2),
  ],
  'main': [
    ('05:55', 150, Name('Intercity', 'අන්තර් නගර'), 90, 0),
    ('07:00', 165, Name('Udarata Menike', 'උඩරට මැණිකේ'), 80, 6),
    ('10:35', 160, Name('Express', 'සීඝ්‍රගාමී'), 76, 9),
    ('15:35', 150, Name('Intercity', 'අන්තර් නගර'), 86, 3),
  ],
  'coast': [
    ('06:55', 230, Name('Ruhunu Kumari', 'රුහුණු කුමාරි'), 72, 10),
    ('08:35', 240, Name('Express', 'සීඝ්‍රගාමී'), 80, 6),
    ('10:30', 225, Name('Galu Kumari', 'ගාලු කුමාරි'), 84, 4),
    ('14:25', 245, Name('Sagarika', 'සාගරිකා'), 77, 7),
  ],
};

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => TimetableScreenState();
}

class TimetableScreenState extends State<TimetableScreen> {
  bool _train = false;
  String _bus = '138';
  String _line = 'kv';

  /// Called from search when the user picks a train line.
  void showTrain(String lineId) {
    if (!_trainTimes.containsKey(lineId)) return;
    setState(() {
      _train = true;
      _line = lineId;
    });
  }

  static String _add(String hhmm, int minutes) {
    final parts = hhmm.split(':').map(int.parse).toList();
    final total = parts[0] * 60 + parts[1] + minutes;
    return '${(total ~/ 60 % 24).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);

    final route = busRoutes.firstWhere((r) => r.number == _bus);
    final line = trainLines.firstWhere((l) => l.id == _line);
    final rows = _train ? _trainTimes[_line]! : _busTimes[_bus]!;
    final accent = _train ? p.trainText : p.brandText;

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(s.t('timetable'), style: headingStyle(s.lang, size: 22, color: Colors.white)),
        const Spacer(),
        const LangToggle(),
      ]),
      const SizedBox(height: 8),
      Text(
        _train ? '${line.title(si)} · ${line.name.of(si)}' : '${route.title(si)} · ${route.number}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(s.t('learned'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
    ]);

    Widget choice(String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap(),
            selectedColor: (_train ? Brand.purple : Brand.cyan).withValues(alpha: 0.16),
            labelStyle: TextStyle(fontWeight: FontWeight.w700, color: selected ? accent : p.ink2),
            showCheckmark: false,
          ),
        );

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, icon: const Icon(Icons.directions_bus_rounded), label: Text(s.t('bus'))),
            ButtonSegment(value: true, icon: const Icon(Icons.train_rounded), label: Text(s.t('train'))),
          ],
          selected: {_train},
          onSelectionChanged: (v) => setState(() => _train = v.first),
          style: ButtonStyle(minimumSize: WidgetStateProperty.all(const Size.fromHeight(46))),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _train
                ? [
                    for (final l in trainLines)
                      choice(l.name.of(si), l.id == _line, () => setState(() => _line = l.id)),
                  ]
                : [
                    for (final r in busRoutes.where((r) => _busTimes.containsKey(r.number)))
                      choice(r.number, r.number == _bus, () => setState(() => _bus = r.number)),
                  ],
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          SizedBox(width: 64, child: Text(s.t('leaves'), style: TextStyle(color: p.ink3, fontSize: 13))),
          const Spacer(),
          Text(s.t('arrives'), style: TextStyle(color: p.ink3, fontSize: 13)),
        ]),
        for (var i = 0; i < rows.length; i++) _row(context, rows[i], highlight: i == 1, accent: accent),
      ],
    );
    return CurvedPage(
      headerHeight: 120,
      gradient: _train ? Brand.trainGradient : Brand.busGradient,
      header: header,
      body: body,
    );
  }

  Widget _row(BuildContext context, Departure d, {required bool highlight, required Color accent}) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    final (leaves, minutes, who, onTimePct, delay) = d;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: highlight ? accent.withValues(alpha: 0.08) : null,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        SizedBox(width: 64, child: Text(leaves, style: headingStyle('en', size: 16))),
        Expanded(
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _train
                  ? const RouteBadge('', train: true, width: 36, height: 24)
                  : RouteBadge(_bus, width: 40, height: 24),
              const SizedBox(width: 6),
              Flexible(
                child: Text(who.of(s.isSi),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.ink2, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(s.minutes(minutes), style: TextStyle(color: p.ink3, fontSize: 12)),
            const SizedBox(height: 4),
            Chip2(
              delay == 0 ? '${s.t('onTime')} $onTimePct%' : '$delay ${s.t('late')}',
              color: onTimePct >= 85 ? Brand.ok : (onTimePct >= 70 ? Brand.warn : Brand.bad),
            ),
          ]),
        ),
        SizedBox(
          width: 64,
          child: Text(_add(leaves, minutes + delay), textAlign: TextAlign.right, style: headingStyle('en', size: 16)),
        ),
      ]),
    );
  }
}
