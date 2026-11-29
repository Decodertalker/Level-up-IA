import 'dart:math' as math;
import 'package:flutter/material.dart';

const bg = Color(0xFF04050D);
const bgTop = Color(0xFF132457);
const panel = Color(0xB30E204E);
const line = Color(0xFF2B4285);
const blue = Color(0xFF36C5FF);
const violet = Color(0xFFA98BFF);
const ink = Color(0xFFEAF4FF);
const muted = Color(0xFFA5BADF);

ThemeData appTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
          primary: blue,
          onPrimary: Color(0xFF050B1F),
          secondary: violet,
          surface: Color(0xFF0E204E),
          onSurface: ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
      ),
    );

/// Fondo con degradado radial para toda la app.
class HoloBackground extends StatelessWidget {
  const HoloBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: bg,
          gradient: RadialGradient(
              center: Alignment(0, -0.65),
              radius: 1.1,
              colors: [bgTop, Color(0xFF070B1C), bg]),
        ),
        child: child,
      );
}

/// Panel redondeado con brillo.
class NeonPanel extends StatelessWidget {
  const NeonPanel({super.key, required this.child, this.accent = blue});
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withValues(alpha: 0.8)),
          boxShadow: [
            BoxShadow(
                color: accent.withValues(alpha: 0.22),
                blurRadius: 22,
                blurStyle: BlurStyle.outer),
          ],
        ),
        child: child,
      );
}

/// Núcleo holográfico animado.
class HoloCore extends StatefulWidget {
  const HoloCore({super.key, required this.level});
  final int level;

  @override
  State<HoloCore> createState() => _HoloCoreState();
}

class _HoloCoreState extends State<HoloCore>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(
      vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      spin.stop();
    } else if (!spin.isAnimating) {
      spin.repeat();
    }
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: CustomPaint(
            painter: _CorePainter(spin),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('NIVEL', style: TextStyle(color: muted, fontSize: 12)),
                Text('${widget.level}',
                    style: const TextStyle(
                        fontSize: 36, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
}

class _CorePainter extends CustomPainter {
  _CorePainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;

    void ring(double r, Color color, double width, int parts, double turn) {
      final step = 2 * math.pi / parts;
      for (var i = 0; i < parts; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r),
            turn + i * step, step * 0.6, false, stroke(color, width));
      }
    }

    canvas.drawCircle(c, 94, stroke(line, 2));
    ring(83, blue, 3, 4, t.value * 2 * math.pi);
    ring(68, violet, 6, 6, -t.value * 4 * math.pi);
    final pulse = math.sin(t.value * 10 * math.pi);
    canvas.drawCircle(c, 53, Paint()..color = const Color(0xFF0B1740));
    canvas.drawCircle(c, 53, stroke(blue, 1));
    canvas.drawCircle(
        c, 45 + 3 * pulse, Paint()..color = blue.withValues(alpha: 0.14));
  }

  @override
  bool shouldRepaint(_CorePainter oldDelegate) => false;
}

const titleStyle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: 5,
    color: ink,
    shadows: [Shadow(color: blue, blurRadius: 16)]);
