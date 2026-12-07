import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Guest profile with settings. Phone + OTP sign-in comes with the backend API.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.s;
    final p = Palette.of(context);

    final header = Row(children: [
      Text(s.t('me'), style: headingStyle(s.lang, size: 26, color: Colors.white)),
      const Spacer(),
      const LangToggle(),
    ]);

    final body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 120),
      children: [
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
              Expanded(child: Text(s.t('guest'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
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
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: Text(s.t('darkMode')),
              value: app.dark,
              onChanged: app.setDark,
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
