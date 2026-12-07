import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'bus_mode_screen.dart';

/// Guest profile with settings. Phone + OTP sign-in comes with the backend API.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editServer(BuildContext context) async {
    final app = AppScope.of(context);
    final s = app.s;
    final field = TextEditingController(text: app.serverUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('serverAddress')),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('serverHelp')),
          const SizedBox(height: 12),
          TextField(
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(hintText: 'https://smart-go-live.onrender.com'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(field.text), child: Text(s.t('save'))),
        ],
      ),
    );
    field.dispose();
    if (saved != null) await app.setServerUrl(saved);
  }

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
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(s.t('testing'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink3)),
        ),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(gradient: Brand.busGradient, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.directions_bus_rounded, color: Colors.white),
              ),
              title: Text(s.t('shareAsBus'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(s.t('shareAsBusSub')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BusModeScreen())),
            ),
            Divider(height: 1, color: p.line),
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: Text(s.t('serverAddress')),
              subtitle: Text(app.serverUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editServer(context),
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
