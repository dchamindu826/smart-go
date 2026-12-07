import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Crowd report for the bus the user is on, plus other reports in order of urgency.
/// Sending to the backend comes next; for now the choice is shown as confirmed.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String? _crowd;

  void _sent() {
    final s = AppScope.of(context).s;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('thanks'))));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final p = Palette.of(context);

    Widget crowd(String id, IconData icon, Color color) {
      final on = _crowd == id;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SoftCard(
          border: on ? color : null,
          onTap: () {
            setState(() => _crowd = id);
            _sent();
          },
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(s.t(id), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            if (on) Icon(Icons.check_circle_rounded, color: color),
          ]),
        ),
      );
    }

    Widget tile(String key, IconData icon, Color color) => Expanded(
          child: SoftCard(
            onTap: _sent,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, color: color),
              ),
              const SizedBox(height: 8),
              Text(s.t(key), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ]),
          ),
        );

    final header = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(s.t('report'), style: headingStyle(s.lang, size: 26, color: Colors.white)),
        const Spacer(),
        const LangToggle(),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        const RouteBadge('138', width: 46, height: 36),
        const SizedBox(width: 10),
        Text(s.isSi ? '138 බස් · පිටකොටුවට' : 'Bus 138 · To Pettah',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ]),
    ]);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
      children: [
        Text(s.t('howCrowded'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        crowd('seats', Icons.event_seat_rounded, Brand.ok),
        crowd('fewSeats', Icons.event_seat_outlined, Brand.ok),
        crowd('standing', Icons.accessibility_new_rounded, Brand.warn),
        crowd('full', Icons.groups_rounded, Brand.bad),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text(s.t('otherReports'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
          Text(s.t('urgentFirst'), style: TextStyle(fontSize: 12, color: p.ink3)),
        ]),
        const SizedBox(height: 10),
        Material(
          color: Brand.bad.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Brand.bad, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: _sent,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: Brand.bad, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.warning_amber_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(s.t('unsafe'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: Brand.bad, borderRadius: BorderRadius.circular(999)),
                          child: Text(s.t('urgent'),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ]),
                      Text(s.t('unsafeSub'), style: TextStyle(fontSize: 13, color: p.ink2)),
                    ]),
                  ),
                ]),
                const Divider(height: 18),
                Text(s.t('call119'), style: const TextStyle(color: Brand.bad, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          tile('didntStop', Icons.do_not_disturb_on_outlined, Brand.warn),
          const SizedBox(width: 8),
          tile('otherProblem', Icons.report_gmailerrorred_rounded, Brand.blue),
          const SizedBox(width: 8),
          tile('rateRide', Icons.star_outline_rounded, Brand.ok),
        ]),
      ],
    );

    return CurvedPage(headerHeight: 110, header: header, body: body);
  }
}
