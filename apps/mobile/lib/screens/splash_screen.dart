import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// Opening screen: the national emblem rises in with a soft golden glow and a light sweep,
/// then "Smart Go", "Your national travel partner" and "Powered by" with the LUMI AI Solutions logo appear.
/// When it finishes, the app opens with a fade. Shorter when the phone asks for less motion.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});

  /// The screen shown after the splash.
  final Widget next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  static const _length = Duration(milliseconds: 3200);

  late final AnimationController _intro = AnimationController(vsync: this, duration: _length);
  late final AnimationController _glow =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_intro.isAnimating || _intro.isCompleted) return;
    final calm = MediaQuery.of(context).disableAnimations;
    if (calm) {
      _intro.value = 1;
      Future.delayed(const Duration(milliseconds: 900), _open);
    } else {
      _intro.forward().whenComplete(_open);
    }
  }

  void _open() {
    if (!mounted || _left) return;
    _left = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 650),
      pageBuilder: (_, __, ___) => widget.next,
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    ));
  }

  @override
  void dispose() {
    _intro.dispose();
    _glow.dispose();
    super.dispose();
  }

  /// Part of the intro between [from] and [to] (0 to 1 of the whole), eased.
  Animation<double> _part(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _intro, curve: Interval(from, to, curve: curve));

  @override
  Widget build(BuildContext context) {
    final si = AppScope.of(context).s.isSi;
    final size = MediaQuery.of(context).size;
    final emblemW = math.min(size.width * 0.42, 190.0);

    final emblemIn = _part(0.0, 0.42, Curves.easeOutBack);
    final emblemFade = _part(0.0, 0.25);
    final sweep = _part(0.38, 0.72, Curves.easeInOut);
    final rings = _part(0.05, 0.75, Curves.easeOut);
    final title = _part(0.42, 0.62);
    final tagline = _part(0.55, 0.78);
    final powered = _part(0.70, 0.92);

    return Scaffold(
      backgroundColor: const Color(0xFF06102E),
      body: Stack(fit: StackFit.expand, children: [
        // Deep blue background with a soft light behind the emblem.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.22),
              radius: 1.05,
              colors: [Color(0xFF1B3A8C), Color(0xFF0B1E4D), Color(0xFF06102E)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        // Expanding rings, like light spreading from the emblem.
        AnimatedBuilder(
          animation: rings,
          builder: (context, _) => CustomPaint(painter: _RingsPainter(rings.value, center: const Alignment(0, -0.22))),
        ),
        SafeArea(
          child: Column(children: [
            const Spacer(flex: 5),
            // Emblem with a breathing golden glow and a light sweep.
            AnimatedBuilder(
              animation: Listenable.merge([_intro, _glow]),
              builder: (context, child) {
                final g = 0.35 + 0.25 * _glow.value;
                return Opacity(
                  opacity: emblemFade.value,
                  child: Transform.translate(
                    offset: Offset(0, 24 * (1 - emblemIn.value)),
                    child: Transform.scale(
                      scale: 0.72 + 0.28 * emblemIn.value,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF5C542).withValues(alpha: g * emblemFade.value),
                              blurRadius: 70,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: SizedBox(
                width: emblemW,
                child: AnimatedBuilder(
                  animation: sweep,
                  builder: (context, child) => ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (rect) {
                      final x = -1.6 + 3.2 * sweep.value;
                      return LinearGradient(
                        begin: Alignment(x - 0.5, -1),
                        end: Alignment(x + 0.5, 1),
                        colors: [
                          Colors.white.withValues(alpha: 0),
                          Colors.white.withValues(alpha: sweep.value > 0 && sweep.value < 1 ? 0.55 : 0),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0.35, 0.5, 0.65],
                      ).createShader(rect);
                    },
                    child: child,
                  ),
                  child: Image.asset(
                    'assets/images/lk_emblem.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    semanticLabel: 'National emblem of Sri Lanka',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 34),
            _FadeUp(
              animation: title,
              child: Text(
                'Smart Go',
                style: headingStyle('en', size: 34, color: Colors.white, weight: FontWeight.w800)
                    .copyWith(letterSpacing: 0.5),
              ),
            ),
            const SizedBox(height: 10),
            _FadeUp(
              animation: tagline,
              child: AnimatedBuilder(
                animation: tagline,
                builder: (context, child) => Text(
                  si ? 'ඔබේ ජාතික ගමන් සහකරු' : 'YOUR NATIONAL TRAVEL PARTNER',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFFF5D27A),
                    fontSize: si ? 18 : 13.5,
                    fontWeight: FontWeight.w700,
                    // Letters draw together as the line appears.
                    letterSpacing: si ? 0.4 : 2.2 + 3 * (1 - tagline.value),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _FadeUp(
              animation: tagline,
              child: Container(
                width: 56,
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: const LinearGradient(colors: [Brand.cyan, Color(0xFFF5C542), Brand.pink]),
                ),
              ),
            ),
            const Spacer(flex: 6),
            _FadeUp(
              animation: powered,
              child: Column(children: [
                Text(
                  'Powered by',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Image.asset(
                  'assets/images/lumi_logo.png',
                  height: 64,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  semanticLabel: 'LUMI AI Solutions',
                ),
              ]),
            ),
            const SizedBox(height: 26),
          ]),
        ),
      ]),
    );
  }
}

class _FadeUp extends StatelessWidget {
  const _FadeUp({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => Opacity(
        opacity: animation.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 14 * (1 - animation.value)), child: child),
      ),
      child: child,
    );
  }
}

/// Thin golden rings spreading out from the emblem and fading.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, {required this.center});

  final double t;
  final Alignment center;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final c = center.alongSize(size);
    final maxR = size.shortestSide * 0.85;
    for (var i = 0; i < 3; i++) {
      final k = (t - i * 0.18).clamp(0.0, 1.0);
      if (k <= 0) continue;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFF5C542).withValues(alpha: 0.28 * (1 - k));
      canvas.drawCircle(c, 60 + maxR * k, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) => old.t != t;
}
