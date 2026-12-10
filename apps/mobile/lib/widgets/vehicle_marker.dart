import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

/// Length of a drawn vehicle in pixels: 26 px at zoom 13.5, growing to 54 px at street
/// level (zoom 18 and closer). A train coach is drawn the same length as the engine.
double vehicleLengthPx(double zoom) => (26 + (zoom - VehicleMarker.dotBelowZoom) * 6.2).clamp(26.0, 54.0);

/// Size of the map marker box. The vehicle is drawn in the middle and turned to its heading.
const double vehicleMarkerBox = 140;

/// A bus or train on the map, as in the Smart Go design:
/// - zoomed out (the whole island or a district): a small coloured dot, blue for buses, purple for trains;
/// - zoomed in: the vehicle seen from above, turned to its heading, sized to the zoom;
/// - at night (dark map): headlight beams, lamps, tail lights and a lit cabin.
class VehicleMarker extends StatelessWidget {
  const VehicleMarker({
    super.key,
    required this.heading,
    required this.lightsOn,
    this.train = false,
    this.label,
    this.selected = false,
  });

  /// The vehicle being followed: drawn a little larger, with its number always shown.
  final bool selected;

  final double? heading;
  final bool lightsOn;
  final bool train;

  /// Bus number shown next to the dot when zoomed out.
  final String? label;

  /// Below this zoom the vehicle is drawn as a dot.
  static const double dotBelowZoom = 13.5;

  @override
  Widget build(BuildContext context) {
    final zoom = MapCamera.of(context).zoom;
    if (zoom < dotBelowZoom) return _dot();

    final length = vehicleLengthPx(zoom);
    final width = train ? length * 32 / 110 : length * 0.4;
    final vehicle = Center(
      child: Transform.rotate(
        angle: (heading ?? 0) * math.pi / 180,
        child: SizedBox(
          width: width,
          height: length,
          child: Stack(clipBehavior: Clip.none, children: [
            // Headlight beam in front.
            Positioned(
              left: -width,
              right: -width,
              bottom: length - 3,
              height: length * 0.95,
              child: _Glow(
                on: lightsOn,
                child: CustomPaint(painter: _BeamPainter()),
              ),
            ),
            // Soft shadow under the body.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(width * 0.25),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 5, offset: const Offset(0, 2))],
                ),
              ),
            ),
            Positioned.fill(child: SvgPicture.string(train ? _trainSvg : _busSvg, fit: BoxFit.fill)),
            // Lit cabin.
            Positioned(
              left: width * 0.22,
              right: width * 0.22,
              top: length * 0.12,
              bottom: length * 0.12,
              child: _Glow(
                on: lightsOn,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFFFFD682).withValues(alpha: 0.5), blurRadius: 9, spreadRadius: 3),
                    ],
                  ),
                ),
              ),
            ),
            // Head lamps.
            for (final x in [0.16, 0.84])
              Positioned(
                left: width * x - 1.5,
                top: 1,
                child: _Glow(on: lightsOn, child: _lamp(const Color(0xFFFFF7D6), const Color(0xE6FFEEAA), length)),
              ),
            // Tail lights (buses and the last carriage).
            if (!train)
              for (final x in [0.16, 0.84])
                Positioned(
                  left: width * x - 1.5,
                  bottom: 1,
                  child: _Glow(on: lightsOn, child: _lamp(const Color(0xFFFF3B30), const Color(0xD9FF3B30), length)),
                ),
          ]),
        ),
      ),
    );
    if (label == null) return vehicle;
    // Number under the vehicle, kept upright whatever the heading.
    return Stack(alignment: Alignment.center, children: [
      vehicle,
      Positioned(
        top: vehicleMarkerBox / 2 + length / 2 + 2,
        child: _NumberTag(label!, color: train ? Brand.purple : (selected ? Brand.navy : Brand.blue)),
      ),
    ]);
  }

  Widget _lamp(Color core, Color glow, double length) {
    final size = length < 40 ? 3.0 : 4.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: core,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: glow, blurRadius: size * 1.5, spreadRadius: size * 0.6)],
      ),
    );
  }

  Widget _dot() {
    final color = train ? Brand.purple : Brand.blue;
    return Center(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: selected ? 22 : 18,
          height: selected ? 22 : 18,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10, spreadRadius: 3),
              BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 3, offset: const Offset(0, 1)),
            ],
          ),
        ),
        if (label != null) ...[
          const SizedBox(width: 4),
          _NumberTag(label!, color: selected ? Brand.navy : color),
        ],
      ]),
    );
  }
}

class _NumberTag extends StatelessWidget {
  const _NumberTag(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

/// A train coach seen from above, behind the engine. Windows light up at night.
class TrainCoachMarker extends StatelessWidget {
  const TrainCoachMarker({super.key, required this.heading, required this.lightsOn});

  final double heading;
  final bool lightsOn;

  @override
  Widget build(BuildContext context) {
    final zoom = MapCamera.of(context).zoom;
    if (zoom < VehicleMarker.dotBelowZoom) return const SizedBox.shrink();
    final length = vehicleLengthPx(zoom);
    final width = length * 32 / 110;
    return Center(
      child: Transform.rotate(
        angle: heading * math.pi / 180,
        child: SizedBox(
          width: width,
          height: length,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(width * 0.2),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 4, offset: const Offset(0, 2))],
                ),
              ),
            ),
            Positioned.fill(child: SvgPicture.string(_coachSvg, fit: BoxFit.fill)),
            Positioned(
              left: width * 0.25,
              right: width * 0.25,
              top: length * 0.08,
              bottom: length * 0.08,
              child: _Glow(
                on: lightsOn,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [BoxShadow(color: const Color(0xFFFFD682).withValues(alpha: 0.45), blurRadius: 8, spreadRadius: 2)],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Fades lights in and out when night starts or ends.
class _Glow extends StatelessWidget {
  const _Glow({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(opacity: on ? 1 : 0, duration: const Duration(milliseconds: 500), child: child),
    );
  }
}

/// Cone of light that widens away from the vehicle.
class _BeamPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.40, h)
      ..lineTo(w * 0.60, h)
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
    final paint = Paint()
      ..shader = RadialGradient(
        center: Alignment.bottomCenter,
        radius: 1.0,
        colors: const [Color(0xD9FFEEAA), Color(0x47FFEEAA), Color(0x00FFEEAA)],
        stops: const [0, 0.55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BeamPainter oldDelegate) => false;
}

/// CTB bus from above (red with yellow stripes), front at the top. Same drawing as the design.
const _busSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 100">
<defs>
<linearGradient id="b" x1="0" x2="1"><stop offset="0" stop-color="#9E1A12"/><stop offset=".5" stop-color="#E5392B"/><stop offset="1" stop-color="#9E1A12"/></linearGradient>
<linearGradient id="r" x1="0" x2="1"><stop offset="0" stop-color="#B8231A"/><stop offset=".45" stop-color="#F0594A"/><stop offset="1" stop-color="#B8231A"/></linearGradient>
<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A9DBFF"/><stop offset="1" stop-color="#1E3A8A"/></linearGradient>
</defs>
<rect x="1.3" y="9" width="3.4" height="5.5" rx="1.3" fill="#9E1A12"/>
<rect x="35.3" y="9" width="3.4" height="5.5" rx="1.3" fill="#9E1A12"/>
<rect x="4" y="3" width="32" height="93" rx="8" fill="url(#b)"/>
<path d="M6.6 7.5 Q20 2.5 33.4 7.5 L31.8 15.5 Q20 13 8.2 15.5 Z" fill="url(#g)"/>
<path d="M9 8 Q13.5 6 18 5.8 L15.2 11.6 Q11.5 12 9.6 12.6 Z" fill="#fff" opacity=".5"/>
<circle cx="8.2" cy="4.9" r="1.5" fill="#FFF4B8"/>
<circle cx="31.8" cy="4.9" r="1.5" fill="#FFF4B8"/>
<rect x="4.6" y="18" width="2.2" height="68" rx="1" fill="#1E3A8A" opacity=".85"/>
<rect x="33.2" y="18" width="2.2" height="68" rx="1" fill="#1E3A8A" opacity=".85"/>
<rect x="8" y="17" width="24" height="72" rx="5" fill="url(#r)"/>
<rect x="8" y="21" width="24" height="4" fill="#F5B800"/>
<rect x="8" y="81" width="24" height="3" fill="#F5B800"/>
<rect x="15" y="40" width="10" height="7" rx="1.5" fill="#B8231A"/>
<rect x="15" y="66" width="10" height="7" rx="1.5" fill="#B8231A" opacity=".8"/>
<rect x="10" y="19" width="2.6" height="66" rx="1.3" fill="#fff" opacity=".28"/>
<rect x="9" y="90.5" width="22" height="3" rx="1.2" fill="#1E3A8A"/>
<rect x="5" y="93" width="3.2" height="2" rx=".6" fill="#FF4D4D"/>
<rect x="31.8" y="93" width="3.2" height="2" rx=".6" fill="#FF4D4D"/>
</svg>
''';

/// Sri Lanka Railways engine from above (blue with a yellow nose), front at the top.
const _trainSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 110">
<defs>
<linearGradient id="b" x1="0" x2="1"><stop offset="0" stop-color="#14284A"/><stop offset=".5" stop-color="#2F5597"/><stop offset="1" stop-color="#14284A"/></linearGradient>
<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A9DBFF"/><stop offset="1" stop-color="#1E3A8A"/></linearGradient>
</defs>
<path d="M3 16 Q3 2 16 2 Q29 2 29 16 V104 Q29 107 26 107 H6 Q3 107 3 104 Z" fill="url(#b)"/>
<path d="M4.5 13 Q5 4 16 4 Q27 4 27.5 13 Z" fill="#F5B800"/>
<path d="M6 15 Q16 11 26 15 L25 21 Q16 18.5 7 21 Z" fill="url(#g)"/>
<path d="M8 15.5 Q11 14 14 13.8 L12.5 18.5 Q10 19 8.5 19.6 Z" fill="#fff" opacity=".5"/>
<rect x="6" y="24" width="20" height="2" fill="#D92D20"/>
<rect x="11" y="34" width="10" height="6" rx="1.2" fill="#14284A"/>
<rect x="11" y="44" width="10" height="6" rx="1.2" fill="#14284A"/>
<rect x="11" y="54" width="10" height="6" rx="1.2" fill="#14284A"/>
<rect x="11" y="64" width="10" height="6" rx="1.2" fill="#14284A"/>
<rect x="11" y="74" width="10" height="6" rx="1.2" fill="#14284A"/>
<circle cx="16" cy="88" r="5" fill="#14284A"/>
<circle cx="16" cy="88" r="3.4" fill="#5D7DB3"/>
<rect x="6" y="100" width="20" height="2" fill="#D92D20"/>
<rect x="13" y="106" width="6" height="4" rx="1" fill="#1F2937"/>
<rect x="7.5" y="26" width="2" height="76" rx="1" fill="#fff" opacity=".2"/>
<circle cx="7" cy="6.5" r="1.3" fill="#FFF4B8"/>
<circle cx="25" cy="6.5" r="1.3" fill="#FFF4B8"/>
</svg>
''';

/// Sri Lanka Railways coach from above (blue with a red band), same size as the engine.
const _coachSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 110">
<defs>
<linearGradient id="c" x1="0" x2="1"><stop offset="0" stop-color="#1B3361"/><stop offset=".5" stop-color="#3A64AE"/><stop offset="1" stop-color="#1B3361"/></linearGradient>
</defs>
<rect x="3" y="2" width="26" height="106" rx="4" fill="url(#c)"/>
<rect x="3" y="10" width="26" height="2" fill="#D92D20"/>
<rect x="3" y="98" width="26" height="2" fill="#D92D20"/>
<rect x="11" y="18" width="10" height="74" rx="2" fill="#14284A"/>
<rect x="12.5" y="20" width="7" height="70" rx="1.5" fill="#5D7DB3" opacity=".55"/>
<rect x="6.5" y="14" width="2" height="82" rx="1" fill="#fff" opacity=".18"/>
<rect x="13" y="0" width="6" height="3" rx="1" fill="#1F2937"/>
<rect x="13" y="107" width="6" height="3" rx="1" fill="#1F2937"/>
</svg>
''';
