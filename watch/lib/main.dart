import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

const blue = Color(0xFF36C5FF);
const violet = Color(0xFFA98BFF);
const muted = Color(0xFFA5BADF);

void main() => runApp(MaterialApp(
      title: 'Level Up',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
            primary: blue, onPrimary: Color(0xFF050B1F), secondary: violet),
      ),
      home: const Start(),
    ));

/// Diseño base para pantalla redonda: anillo y contenido centrado.
class WatchPage extends StatelessWidget {
  const WatchPage(
      {super.key, required this.children, this.progress = 1, this.ring = blue});
  final List<Widget> children;
  final double progress;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.of(context).size.shortestSide;
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        Padding(
          padding: const EdgeInsets.all(4),
          child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 5,
              color: ring,
              backgroundColor: const Color(0xFF14224D)),
        ),
        Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
                horizontal: side * 0.14, vertical: side * 0.12),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ]),
    );
  }
}

Widget label(String text,
        {double size = 13, Color color = Colors.white, bool bold = false}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: size,
              color: color,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
    );

class Start extends StatelessWidget {
  const Start({super.key});

  void _go(BuildContext context, Widget page) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => WatchPage(children: [
        label('LEVEL UP', size: 16, color: blue, bold: true),
        label('¿Cómo estás?', color: muted),
        FilledButton(
            onPressed: () => _go(context, const Workout(light: false)),
            child: const Text('Bien')),
        OutlinedButton(
            onPressed: () => _go(context, const Workout(light: true)),
            child: const Text('Cansado')),
        TextButton(
            onPressed: () => _go(context, const Recovery()),
            child: const Text('Enfermo')),
      ]);
}

class Recovery extends StatelessWidget {
  const Recovery({super.key});

  @override
  Widget build(BuildContext context) => WatchPage(ring: violet, children: [
        label('RECUPERACIÓN', color: violet, bold: true),
        label('Hoy descansa e hidrátate. Si empeoras o la fiebre persiste, busca atención médica.', size: 12),
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver')),
      ]);
}

class Workout extends StatefulWidget {
  const Workout({super.key, required this.light});
  final bool light;

  @override
  State<Workout> createState() => _WorkoutState();
}

class _WorkoutState extends State<Workout> {
  // Rutina de ejemplo; luego llegará desde el teléfono.
  late final List<String> exercises = widget.light
      ? ['Press con mancuernas', 'Remo en máquina']
      : ['Press con mancuernas', 'Remo en máquina', 'Press de hombro'];
  late final int sets = widget.light ? 2 : 3;
  static const restSeconds = 60;

  int done = 0;
  DateTime? restEnd;
  Timer? timer;

  int get total => exercises.length * sets;

  // Cronómetro del entrenamiento.
  final watch = Stopwatch()..start();
  Timer? clock;

  String get elapsed {
    final t = watch.elapsed;
    return '${t.inMinutes}:${(t.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  /// Lo que toca después de la serie actual.
  String get upNext {
    final n = done + 1;
    if (n >= total) return 'Última serie';
    if (n % sets == 0) return 'Sigue: ${exercises[n ~/ sets]}';
    return 'Sigue: serie ${n % sets + 1}';
  }

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (watch.isRunning) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    clock?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  void _completeSet() {
    HapticFeedback.mediumImpact();
    setState(() {
      done++;
      if (done >= total) {
        watch.stop();
        return;
      }
      restEnd = DateTime.now().add(const Duration(seconds: restSeconds));
      timer?.cancel();
      timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (DateTime.now().isBefore(restEnd!)) {
          setState(() {});
        } else {
          _endRest();
        }
      });
    });
  }

  void _endRest() {
    timer?.cancel();
    HapticFeedback.vibrate();
    setState(() => restEnd = null);
  }

  @override
  Widget build(BuildContext context) {
    if (done >= total) {
      return WatchPage(ring: violet, children: [
        label('¡Misión cumplida!', size: 18, bold: true),
        label('Tiempo: $elapsed', color: blue, bold: true),
        label('${exercises.length} ejercicios · $total series', color: muted),
        FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Terminar')),
      ]);
    }
    if (restEnd != null) {
      final ms = restEnd!.difference(DateTime.now()).inMilliseconds;
      final left = (ms / 1000).ceil().clamp(0, restSeconds);
      return WatchPage(ring: violet, progress: left / restSeconds, children: [
        label('DESCANSO', color: violet, bold: true),
        label('$left', size: 48, bold: true),
        label(done % sets == 0 ? 'Sigue: ${exercises[done ~/ sets]}' : 'Sigue: serie ${done % sets + 1}', size: 12, color: muted),
        label(elapsed, size: 12, color: blue),
        TextButton(onPressed: _endRest, child: const Text('Saltar')),
      ]);
    }
    return WatchPage(progress: done / total, children: [
      label(elapsed, size: 12, color: blue, bold: true),
      label(exercises[done ~/ sets], size: 15, bold: true),
      label('Serie ${done % sets + 1} de $sets · 12 reps', color: muted),
      FilledButton(onPressed: _completeSet, child: const Text('Hecho')),
      label(upNext, size: 11, color: muted),
    ]);
  }
}
