import 'dart:async';
import 'package:flutter/material.dart';
import '../ai.dart';
import '../state.dart';
import '../theme.dart';
import 'ai_setup.dart';
import 'chat.dart';
import 'checkin.dart';
import 'health_card.dart';
import 'mission.dart';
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
    if (s == AppLifecycleState.resumed) _tick();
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
      title: 'MISIÓN DEL DÍA',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (state.busy) ...[
          const Text('Generando tu misión…', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          const LinearProgressIndicator(),
        ] else if (plan == null) ...[
          Text(
              state.day['mood'] == null
                  ? 'Cuéntame cómo estás para crear tu misión.'
                  : 'Aún no hay misión.',
              textAlign: TextAlign.center),
          if (state.day['mood'] != null) ...[
            const SizedBox(height: 10),
            FilledButton(
                onPressed: state.generatePlan,
                child: const Text('Crear misión')),
          ],
        ] else ...[
          Text('${plan['titulo'] ?? 'Plan de hoy'}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('${plan['mensaje'] ?? ''}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted)),
          const SizedBox(height: 12),
          if (state.exercises.isEmpty)
            const Text('Hoy toca recuperar.', textAlign: TextAlign.center)
          else
            FilledButton(
                onPressed: () => _open(Mission(state: state)),
                child: Text(
                    'Abrir rutina  [${state.completedSets}/${state.totalSets}]')),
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
                      Row(children: [
                        const Expanded(child: Text('LEVEL UP', style: titleStyle)),
                        IconButton(
                          tooltip: 'Ajustes',
                          icon: const Icon(Icons.tune, color: blue),
                          onPressed: () => _open(Settings(
                              state: state,
                              onEdit: widget.onEdit,
                              onDelete: widget.onDelete)),
                        ),
                      ]),
                      Text(
                          'NIVEL ${state.level}  ·  RANGO ${state.rank}  ·  ${state.xp % 100}/100 XP',
                          style: const TextStyle(color: blue, fontSize: 12)),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                          value: (state.xp % 100) / 100, minHeight: 6),
                      const SizedBox(height: 16),
                      HealthCard(
                          key: const ValueKey('salud'),
                          onData: () {
                            if (mounted) setState(() {});
                          }),
                      if (tip != null)
                        Padding(
                          key: const ValueKey('consejo'),
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text('▶ $tip',
                              style: const TextStyle(color: violet)),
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
                      if (pending != null)
                        CheckIn(
                            key: ValueKey('${pending.ask}${pending.meal}'),
                            state: state,
                            pending: pending),
                      if (state.aiActive) ...[
                        _mission(),
                        _more(),
                        FilledButton(
                            onPressed: () => _open(Chat(state: state)),
                            child: const Text('Hablar con el Coach')),
                        const SizedBox(height: 8),
                        OutlinedButton(
                            onPressed: state.busy
                                ? null
                                : state.askMoodAgain,
                            child: const Text('Cambió algo en mi estado')),
                      ],
                    ]),
              );
            },
          ),
        ),
      );
}
