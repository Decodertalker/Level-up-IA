import 'dart:math' as math;
import 'package:flutter/material.dart';

const bg = Color(0xFF010207);
const bgTop = Color(0xFF0A1D4A);
const panel = Color(0xCC061230);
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
            minimumSize: const Size.fromHeight(50),
            shape: const BeveledRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)))),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: blue),
            shape: const BeveledRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)))),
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
              colors: [bgTop, Color(0xFF040A1D), bg]),
        ),
        child: child,
      );
}

/// Ventana holográfica con marco luminoso.
class NeonPanel extends StatelessWidget {
  const NeonPanel(
      {super.key, required this.child, this.accent = blue, this.title});
  final Widget child;
  final Color accent;
  final String? title;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        child: CustomPaint(
          painter: _FramePainter(accent),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        border: Border.symmetric(
                            horizontal: BorderSide(
                                color: accent.withValues(alpha: 0.7))),
                        gradient: LinearGradient(colors: [
                          Colors.transparent,
                          accent.withValues(alpha: 0.2),
                          Colors.transparent
                        ]),
                      ),
                      child: Text('◆  ${title!}  ◆',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                              color: ink,
                              shadows: [Shadow(color: accent, blurRadius: 12)])),
                    ),
                  child,
                ]),
          ),
        ),
      );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.accent);
  final Color accent;

  Path _shape(Rect r, double cut) => Path()
    ..moveTo(r.left + cut, r.top)
    ..lineTo(r.right - cut, r.top)
    ..lineTo(r.right, r.top + cut)
    ..lineTo(r.right, r.bottom - cut)
    ..lineTo(r.right - cut, r.bottom)
    ..lineTo(r.left + cut, r.bottom)
    ..lineTo(r.left, r.bottom - cut)
    ..lineTo(r.left, r.top + cut)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final outer = _shape(r, 18);
    canvas.drawPath(outer, Paint()..color = panel);
    Paint stroke(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = c;
    canvas.drawPath(
        outer,
        stroke(accent.withValues(alpha: 0.55), 5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(outer, stroke(accent, 1.2));
    canvas.drawPath(_shape(r.deflate(6), 14),
        stroke(accent.withValues(alpha: 0.28), 0.8));
    // Barras de luz arriba y abajo.
    final bar = Paint()
      ..strokeWidth = 4
      ..color = accent;
    final w = size.width;
    final h = size.height;
    canvas.drawLine(Offset(w * 0.28, 0), Offset(w * 0.72, 0), bar);
    canvas.drawLine(Offset(w * 0.38, h), Offset(w * 0.62, h), bar);
    final side = (h * 0.18).clamp(10.0, 60.0);
    canvas.drawLine(Offset(0, h / 2 - side), Offset(0, h / 2 + side), bar);
    canvas.drawLine(Offset(w, h / 2 - side), Offset(w, h / 2 + side), bar);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.accent != accent;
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
