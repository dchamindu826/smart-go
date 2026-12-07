import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Sri Lanka national flag, waving slowly like cloth in a light breeze.
/// The flag is cut into thin vertical strips; each strip moves up and down on a
/// sine wave that travels away from the pole, with soft light and shade.
class WavingFlag extends StatefulWidget {
  const WavingFlag({super.key, this.width = 54});

  /// Flag width. The height follows the flag's 3:2 shape.
  final double width;

  @override
  State<WavingFlag> createState() => _WavingFlagState();
}

class _WavingFlagState extends State<WavingFlag> with SingleTickerProviderStateMixin {
  static const _asset = 'assets/images/lk_flag.png';
  static const _strips = 18;

  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the phone's "reduce motion" setting.
    if (MediaQuery.of(context).disableAnimations) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = w * 2 / 3;
    final stripW = w / _strips;
    final amplitude = h * 0.07;
    final image = Image.asset(_asset, width: w, height: h, fit: BoxFit.fill, filterQuality: FilterQuality.medium);

    return Semantics(
      label: 'Sri Lanka flag',
      image: true,
      child: RepaintBoundary(
        child: SizedBox(
          width: w,
          height: h + amplitude * 2,
          child: AnimatedBuilder(
            animation: _wave,
            builder: (context, _) {
              final t = _wave.value * 2 * math.pi;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < _strips; i++)
                    _strip(i, t, stripW, w, h, amplitude, image),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _strip(int i, double t, double stripW, double w, double h, double amplitude, Widget image) {
    final x = i / (_strips - 1);
    // The side at the pole stays still; the free end moves the most.
    final phase = t - x * 2.4 * math.pi;
    final lift = math.sin(phase) * amplitude * (0.25 + 0.75 * x);
    final shade = math.cos(phase) * (0.10 + 0.08 * x);
    return SizedBox(
      width: stripW,
      height: h + amplitude * 2,
      child: Transform.translate(
        offset: Offset(0, amplitude + lift),
        child: ClipRect(
          child: SizedBox(
            width: stripW,
            height: h,
            child: Stack(
              fit: StackFit.expand,
              children: [
                OverflowBox(
                  minWidth: w,
                  maxWidth: w,
                  minHeight: h,
                  maxHeight: h,
                  alignment: Alignment(2 * x - 1, 0),
                  child: image,
                ),
                ColoredBox(
                  color: shade > 0
                      ? Colors.white.withValues(alpha: shade * 0.6)
                      : Colors.black.withValues(alpha: -shade),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
