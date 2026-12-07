import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// Blue header with the curved bottom-right corner, followed by a body
/// whose top-left corner curves the other way (the S-curve from the design).
/// The header grows with its content, so larger text (Sinhala, or the phone's text size)
/// never runs into the body. [headerHeight] is the smallest height below the status bar.
class CurvedPage extends StatelessWidget {
  const CurvedPage({
    super.key,
    required this.header,
    required this.body,
    required this.headerHeight,
    this.gradient = Brand.busGradient,
  });

  final Widget header;
  final Widget body;
  final double headerHeight;
  final Gradient gradient;

  static const double overlap = 44;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final top = MediaQuery.of(context).padding.top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: top + headerHeight + overlap),
          child: Container(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: const BorderRadius.only(bottomRight: Radius.circular(overlap)),
            ),
            // Extra space at the bottom: the body slides up over it by [overlap].
            padding: EdgeInsets.fromLTRB(20, top + 14, 20, overlap + 10),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: header,
            ),
          ),
        ),
        Expanded(
          child: Transform.translate(
            offset: const Offset(0, -overlap),
            child: Container(
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(overlap)),
              ),
              clipBehavior: Clip.antiAlias,
              child: body,
            ),
          ),
        ),
      ],
    );
  }
}

/// Route number badge, e.g. "138" on the blue gradient.
class RouteBadge extends StatelessWidget {
  const RouteBadge(this.code, {super.key, this.train = false, this.width = 56, this.height = 46});

  final String code;
  final bool train;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: train ? Brand.trainGradient : Brand.busGradient,
        borderRadius: BorderRadius.circular(14),
      ),
      child: train
          ? const Icon(Icons.train_rounded, color: Colors.white)
          : Text(code,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: height >= 40 ? 18 : 12)),
    );
  }
}

/// Rounded card on the soft grey surface.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.onTap, this.border});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Material(
      color: p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: border == null ? BorderSide.none : BorderSide(color: border!, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// EN | සිං switch shown on the blue header.
class LangToggle extends StatelessWidget {
  const LangToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    Widget item(String id, String label) {
      final on = app.lang == id;
      return GestureDetector(
        onTap: () => app.setLang(id),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(label,
              style: TextStyle(
                color: on ? Brand.blue : Colors.white,
                fontWeight: FontWeight.w700,
                // The Sinhala label uses Abhaya Libre, which needs a bigger size to match "EN".
                fontFamily: id == 'si' ? Fonts.sinhala : null,
                fontSize: id == 'si' ? 16 : 14,
                height: 1.1,
              )),
        ),
      );
    }

    return Semantics(
      label: 'Language',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [item('en', 'EN'), item('si', 'සිං')]),
      ),
    );
  }
}

/// Small rounded label, e.g. "On time".
class Chip2 extends StatelessWidget {
  const Chip2(this.text, {super.key, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

/// Dialog to set the live server address (Me → Server address, and the Live tab when offline).
Future<void> editServerAddress(BuildContext context) async {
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
          decoration: const InputDecoration(hintText: 'https://your-server.lk'),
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
