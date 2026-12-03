import 'package:flutter/material.dart';

const bg = Color(0xFF000000);
const panel = Color(0xFF0B0B0D);
const line = Color(0xFF2A2A2E);
const red = Color(0xFFD12B38);
const red2 = Color(0xFF8C1622);
const ink = Color(0xFFEFE6D4);
const muted = Color(0xFFA39A8C);
const dim = Color(0xFF666059);

ThemeData appTheme() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
          primary: red,
          onPrimary: Colors.white,
          secondary: red,
          surface: Color(0xFF111113),
          onSurface: ink),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: red, linearTrackColor: Color(0xFF232323)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: muted,
            side: const BorderSide(color: line),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      ),
    );

/// Fondo negro con humo y nubes de grabado japonés.
class HoloBackground extends StatelessWidget {
  const HoloBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: bg,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/orn.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              opacity: const AlwaysStoppedAnimation(0.8)),
          child,
        ]),
      );
}

/// Panel casi transparente con borde fino y etiqueta roja.
class NeonPanel extends StatelessWidget {
  const NeonPanel(
      {super.key, required this.child, this.accent = red, this.title, this.kanji});
  final Widget child;
  final Color accent;
  final String? title;
  final String? kanji;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0x08FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x22FFFFFF)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(children: [
                    if (kanji != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Text(kanji!,
                            style: TextStyle(
                                color: accent,
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                      ),
                    Expanded(
                      child: Text(title!,
                          style: const TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.5)),
                    ),
                  ]),
                ),
              child,
            ]),
      );
}

const titleStyle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: 2,
    color: ink);
