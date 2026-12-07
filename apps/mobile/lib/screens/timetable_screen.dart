import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Sample learned timetable: leaves, minutes, operator, on-time %, usual delay.
const _rows = [
  ('06:00', 45, 'CTB', 92, 0),
  ('06:15', 54, 'Private', 74, 4),
  ('06:30', 58, 'CTB', 70, 6),
  ('06:45', 50, 'CTB', 88, 2),
  ('07:00', 67, 'Private', 61, 9),
  ('07:20', 62, 'CTB', 80, 3),
];

class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key});

  String _add(String hhmm, int minutes) {
    final parts = hhmm.split(':').map(int.parse).toList();
    final total = parts[0] * 60 + parts[1] + minutes;
    return '${(total ~/ 60 % 24).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);
    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(s.t('timetable'), style: headingStyle(s.lang, size: 26, color: Colors.white)),
        const Spacer(),
        const LangToggle(),
      ]),
      const SizedBox(height: 8),
      Text(s.isSi ? 'පිටකොටුව → මහරගම · 138' : 'Pettah → Maharagama · 138',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(s.t('learned'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
    ]);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      children: [
        Row(children: [
          SizedBox(width: 70, child: Text(s.t('leaves'), style: TextStyle(color: p.ink3, fontSize: 13))),
          const Spacer(),
          Text(s.t('arrives'), style: TextStyle(color: p.ink3, fontSize: 13)),
        ]),
        for (var i = 0; i < _rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: i == 1 ? Brand.cyan.withValues(alpha: 0.10) : null,
              border: Border(bottom: BorderSide(color: p.line)),
            ),
            child: Row(children: [
              SizedBox(
                width: 70,
                child: Text(_rows[i].$1, style: headingStyle('en', size: 18)),
              ),
              Expanded(
                child: Column(children: [
                  SizedBox(
                    width: 136,
                    child: Row(children: [
                      RouteBadge('138', width: 40, height: 24),
                      const SizedBox(width: 6),
                      Text(_rows[i].$3, style: TextStyle(color: p.ink2, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  Text(s.minutes(_rows[i].$2), style: TextStyle(color: p.ink3, fontSize: 12)),
                  const SizedBox(height: 4),
                  Chip2(
                    _rows[i].$5 == 0 ? '${s.t('onTime')} ${_rows[i].$4}%' : '${_rows[i].$5} ${s.t('late')}',
                    color: _rows[i].$4 >= 85 ? Brand.ok : (_rows[i].$4 >= 70 ? Brand.warn : Brand.bad),
                  ),
                ]),
              ),
              SizedBox(
                width: 70,
                child: Text(_add(_rows[i].$1, _rows[i].$2 + _rows[i].$5),
                    textAlign: TextAlign.right, style: headingStyle('en', size: 18)),
              ),
            ]),
          ),
      ],
    );
    return CurvedPage(headerHeight: 130, header: header, body: body);
  }
}
