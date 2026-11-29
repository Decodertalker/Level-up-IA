import 'dart:convert';
import 'package:flutter/material.dart';
import '../ai.dart';
import '../store.dart';
import '../theme.dart';
import 'ai_setup.dart';
import 'chat.dart';

/// Plan del día generado por la IA.
class CoachCard extends StatefulWidget {
  const CoachCard({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<CoachCard> createState() => _CoachCardState();
}

class _CoachCardState extends State<CoachCard> with WidgetsBindingObserver {
  static const moods = [
    'Bien', 'Con energía', 'Cansado', 'Estrés o ánimo bajo',
    'Dolor o golpe', 'Enfermo'
  ];

  final note = TextEditingController();
  bool active = false;
  bool busy = false;
  String mood = 'Bien';
  String? plan;
  String? error;
  String? planDay;

  String get today => DateTime.now().toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    note.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && planDay != today) _load();
  }

  /// Si es un día nuevo, genera el plan sin que tengas que pedirlo.
  Future<void> _load() async {
    final key = await Store.text('ia_clave');
    final raw = await Store.text('ia_plan');
    Map<String, dynamic>? saved;
    if (raw != null) {
      try {
        saved = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    if (!mounted) return;
    final current = saved != null && saved['day'] == today;
    setState(() {
      active = key != null;
      plan = current ? saved!['text'] as String? : null;
      mood = current ? (saved!['mood'] as String? ?? 'Bien') : 'Bien';
      planDay = current ? today : null;
    });
    if (active && !current) {
      await HealthSnapshot.loaded.future
          .timeout(const Duration(seconds: 8), onTimeout: () {});
      if (mounted) await _generate();
    }
  }

  Future<void> _generate() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final detail = note.text.trim();
    try {
      final text = await Ai.ask(widget.profile, [
        {
          'role': 'user',
          'text': 'Hoy me siento: $mood.'
              '${detail.isEmpty ? '' : ' Detalle: $detail.'}\n'
              'Dame mi plan de hoy, breve: 1) mensaje del coach, 2) rutina con '
              'ejercicios, series, repeticiones y descanso según mi equipo y tiempo '
              '(o descanso si corresponde), 3) comidas del día, 4) un hábito de salud.'
        }
      ]);
      await Store.setText(
          'ia_plan', jsonEncode({'day': today, 'mood': mood, 'text': text}));
      if (mounted) {
        setState(() {
          plan = text;
          planDay = today;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _setup() async {
    final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => AiSetup(profile: widget.profile)));
    if (ok == true) await _load();
  }

  @override
  Widget build(BuildContext context) => NeonPanel(
        accent: violet,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('COACH',
              style: TextStyle(color: violet, letterSpacing: 3, fontSize: 11)),
          const SizedBox(height: 8),
          if (!active) ...[
            Text('¡Listo, ${widget.profile['nombre']}! Activa la IA para recibir tus misiones.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _setup, child: const Text('Activar IA')),
          ] else ...[
            const Text('¿Cómo estás hoy?',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final m in moods)
                ChoiceChip(
                  label: Text(m),
                  selected: mood == m,
                  shape: const StadiumBorder(),
                  onSelected: busy ? null : (_) => setState(() => mood = m),
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: note,
              decoration: const InputDecoration(
                  hintText: 'Detalle (opcional): me duele el hombro…'),
            ),
            const SizedBox(height: 12),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.redAccent)),
            if (plan != null) ...[
              const SizedBox(height: 8),
              SelectableText(plan!, style: const TextStyle(height: 1.45)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy ? null : _generate,
              child: Text(plan == null ? 'Crear mi plan de hoy' : 'Actualizar plan'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder()),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                      builder: (_) => Chat(profile: widget.profile))),
              child: const Text('Hablar con el Coach'),
            ),
            TextButton(onPressed: _setup, child: const Text('Cambiar clave')),
          ],
        ]),
      );
}
