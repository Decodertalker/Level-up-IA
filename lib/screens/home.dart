import 'dart:async';
import 'package:flutter/material.dart';
import '../ai.dart';
import '../state.dart';
import '../theme.dart';
import 'ai_setup.dart';
import 'camera.dart';
import 'chat.dart';
import 'checkin.dart';
import 'health_card.dart';
import 'mission.dart';
import 'music.dart';
import 'settings.dart';

class Home extends StatefulWidget {
  const Home(
      {super.key,
      required this.profile,
      required this.onEdit,
      required this.onDelete});
  final Map<String, dynamic> profile;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  late final state = AppState(widget.profile);
  Timer? clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.load();
    // Revisa cada minuto si ya toca preguntar algo.
    clock = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    super.dispose();
  }

  Future<void> _tick() async {
    if (!state.ready) return;
    await state.newDayIfNeeded();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _tick().then((_) {
        if (state.ready) state.applyAnswers();
      });
    }
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  /// Indicación según los datos de Samsung Health.
  String? get advice {
    final n = HealthSnapshot.numbers;
    final sleep = n['sueno'];
    if (sleep != null && sleep < 360) {
      return 'Dormiste menos de 6 horas. Hoy baja la intensidad y acuéstate antes.';
    }
    final steps = n['pasos'];
    final hour = DateTime.now().hour;
    if (steps != null && hour >= 10 && hour <= 21) {
      final expected = 7000 * (hour - 7) / 14;
      if (steps < expected * 0.6) {
        return 'Llevas $steps pasos. Camina 10 minutos cuando puedas.';
      }
      if (steps >= 7000) return '¡$steps pasos! Gran movimiento hoy.';
    }
    return null;
  }

  Widget _mission() {
    final plan = state.plan;
    return NeonPanel(
      title: 'MISIÓN DIARIA',
      kanji: '任務',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (state.busy) ...[
          const Text('Generando tu misión…', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const LinearProgressIndicator(),
        ] else if (plan == null) ...[
          Text(
              state.day['mood'] == null
                  ? 'Responde cómo estás para recibir tu misión.'
                  : 'Aún no hay misión.',
              textAlign: TextAlign.center),
          if (state.day['mood'] != null) ...[
            const SizedBox(height: 10),
            FilledButton(
                onPressed: state.generatePlan,
                child: const Text('Crear misión')),
          ],
        ] else ...[
          Text('[${plan['titulo'] ?? 'Plan de hoy'} ha llegado]',
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text('${plan['mensaje'] ?? ''}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted)),
          const SizedBox(height: 16),
          if (state.exercises.isEmpty)
            const Text('Hoy toca recuperar.', textAlign: TextAlign.center)
          else ...[
            const Text('META',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    letterSpacing: 4,
                    decoration: TextDecoration.underline,
                    decorationColor: red,
                    shadows: [Shadow(color: red, blurRadius: 14)])),
            const SizedBox(height: 10),
            for (var i = 0; i < state.exercises.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text('${state.exercises[i]['nombre']}')),
                  Text(
                      '[${state.doneSets(i)}/${state.setsOf(state.exercises[i])}]'),
                  const SizedBox(width: 8),
                  Icon(
                      state.doneSets(i) >= state.setsOf(state.exercises[i])
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 18),
                ]),
              ),
            const SizedBox(height: 14),
            FilledButton(
                onPressed: () => _open(Mission(state: state)),
                child: const Text('Iniciar misión')),
          ],
        ],
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(state.error!,
                style: const TextStyle(color: Colors.redAccent)),
          ),
      ]),
    );
  }

  Widget _more() {
    final plan = state.plan;
    if (plan == null) return const SizedBox.shrink();
    return NeonPanel(
      child: Column(children: [
        ExpansionTile(
          title: const Text('Comidas'),
          shape: const Border(),
          collapsedShape: const Border(),
          children: [
            for (final m in meals)
              ListTile(
                title: Text(m),
                subtitle: Text(
                    '${state.mealSuggestion(m) ?? 'Sin sugerencia'}'
                    '${state.eaten[m] == null ? '' : '\nRegistrado: ${state.eaten[m]}'}'),
              ),
          ],
        ),
        CheckboxListTile(
          value: state.day['habit'] == true,
          onChanged: (_) => state.completeHabit(),
          title: Text('${plan['habito'] ?? 'Hábito del día'}'),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              if (!state.ready) {
                return const Center(child: CircularProgressIndicator());
              }
              final pending = state.pending;
              final tip = advice;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                          child: Image.asset('assets/calavera.png',
                              height: 190, fit: BoxFit.contain)),
                      Row(children: [
                        const Expanded(child: Text('LEVEL UP', style: titleStyle)),
                        IconButton(
                          tooltip: 'Ajustes',
                          icon: const Icon(Icons.tune, color: red),
                          onPressed: () => _open(Settings(
                              state: state,
                              onEdit: widget.onEdit,
                              onDelete: widget.onDelete)),
                        ),
                      ]),
                      Text(
                          'NIVEL ${state.level}  ·  RANGO ${state.rank}  ·  ${state.xp % 100}/100 XP',
                          style: const TextStyle(color: red, fontSize: 12)),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                          value: (state.xp % 100) / 100, minHeight: 6),
                      const SizedBox(height: 16),
                      HealthCard(
                          key: const ValueKey('salud'),
                          gymTime: state.gymTime,
                          trainingDay: state.isTrainingDay,
                          onData: () {
                            if (mounted) setState(() {});
                          }),
                      if (tip != null)
                        Padding(
                          key: const ValueKey('consejo'),
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text('▶ $tip',
                              style: const TextStyle(color: red)),
                        ),
                      if (!state.aiActive)
                        FilledButton(
                          key: const ValueKey('activar'),
                          onPressed: () async {
                            final ok = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        AiSetup(profile: widget.profile)));
                            if (ok == true) await state.load();
                          },
                          child: const Text('Activar IA'),
                        ),
                      // Las consultas llegan como notificación; aquí solo
                      // queda un acceso por si la descartaste.
                      if (pending?.ask == Ask.schedule)
                        CheckIn(
                            key: const ValueKey('horario'),
                            state: state,
                            pending: pending!)
                      else if (pending != null)
                        Padding(
                          key: const ValueKey('pendiente'),
                          padding: const EdgeInsets.only(bottom: 14),
                          child: OutlinedButton.icon(
                              onPressed: () => _open(Consult(state: state)),
                              icon: const Icon(Icons.notifications_active),
                              label: const Text('Consulta pendiente')),
                        ),
                      if (state.aiActive) ...[
                        _mission(),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: FilledButton.icon(
                              onPressed: () => _open(CameraCoach(state: state)),
                              icon: const Icon(Icons.photo_camera),
                              label: const Text('Evaluar con la cámara')),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: OutlinedButton.icon(
                              onPressed: () => _open(MusicScreen(state: state)),
                              icon: const Icon(Icons.music_note),
                              label: const Text('Música y recomendaciones')),
                        ),
                        _more(),
                        FilledButton(
                            onPressed: () => _open(Chat(state: state)),
                            child: const Text('Hablar con el Coach')),
                        const SizedBox(height: 8),
                        OutlinedButton(
                            onPressed: state.busy
                                ? null
                                : () async {
                                    await state.askMoodAgain();
                                    if (mounted) _open(Consult(state: state));
                                  },
                            child: const Text('Cambió algo en mi estado')),
                      ],
                    ]),
              );
            },
          ),
        ),
      );
}
