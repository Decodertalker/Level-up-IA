import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state.dart';
import '../theme.dart';

/// La rutina, un ejercicio a la vez.
class Mission extends StatefulWidget {
  const Mission({super.key, required this.state});
  final AppState state;

  @override
  State<Mission> createState() => _MissionState();
}

class _MissionState extends State<Mission> {
  Timer? timer;
  DateTime? restEnd;

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  int get restLeft => restEnd == null
      ? 0
      : (restEnd!.difference(DateTime.now()).inMilliseconds / 1000).ceil();

  Future<void> _done(int i, int seconds) async {
    HapticFeedback.mediumImpact();
    await widget.state.completeSet(i);
    if (!mounted || widget.state.completedSets >= widget.state.totalSets) return;
    timer?.cancel();
    setState(() => restEnd =
        DateTime.now().add(Duration(seconds: seconds.clamp(10, 600))));
    timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (restLeft <= 0) {
        _skip();
        HapticFeedback.vibrate();
      } else {
        setState(() {});
      }
    });
  }

  void _skip() {
    timer?.cancel();
    setState(() => restEnd = null);
  }

  @override
  Widget build(BuildContext context) => HoloBackground(
        child: Scaffold(
          appBar: AppBar(backgroundColor: Colors.transparent),
          body: ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              final s = widget.state;
              final list = s.exercises;
              var current = -1;
              for (var i = 0; i < list.length; i++) {
                if (s.doneSets(i) < s.setsOf(list[i])) {
                  current = i;
                  break;
                }
              }
              return ListView(padding: const EdgeInsets.all(20), children: [
                LinearProgressIndicator(
                    value: s.totalSets == 0
                        ? 0
                        : (s.completedSets / s.totalSets).clamp(0.0, 1.0),
                    minHeight: 8),
                const SizedBox(height: 16),
                if (current < 0)
                  const NeonPanel(
                    title: 'MISIÓN CUMPLIDA',
                    child: Text('¡Así se sube de nivel!',
                        textAlign: TextAlign.center),
                  )
                else if (restEnd != null)
                  NeonPanel(
                    title: 'DESCANSO',
                    accent: violet,
                    child: Column(children: [
                      Text('$restLeft',
                          style: const TextStyle(
                              fontSize: 72, fontWeight: FontWeight.w800)),
                      Text('Sigue: ${list[current]['nombre']}',
                          textAlign: TextAlign.center),
                      TextButton(
                          onPressed: _skip,
                          child: const Text('Saltar descanso')),
                    ]),
                  )
                else
                  NeonPanel(
                    title: 'EJERCICIO ${current + 1} DE ${list.length}',
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${list[current]['nombre']}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          Text(
                              'Serie ${s.doneSets(current) + 1} de ${s.setsOf(list[current])}  ·  ${list[current]['reps']} reps',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: muted)),
                          const SizedBox(height: 18),
                          FilledButton(
                              onPressed: () => _done(
                                  current,
                                  int.tryParse(
                                          '${list[current]['descanso']}') ??
                                      60),
                              child: const Text('Serie completada')),
                        ]),
                  ),
              ]);
            },
          ),
        ),
      );
}
