import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';

Future<String?> pickTime(BuildContext context, String current) async {
  final p = current.split(':');
  final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
  if (t == null) return null;
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// Editor de días y hora de gym.
class ScheduleForm extends StatefulWidget {
  const ScheduleForm({super.key, required this.state, this.onSaved});
  final AppState state;
  final VoidCallback? onSaved;

  @override
  State<ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<ScheduleForm> {
  late final days = widget.state.trainDays.toSet();
  late String gym = '${widget.state.settings?['gym'] ?? '18:00'}';

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('¿Qué días entrenas?'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [
          for (var d = 1; d <= 7; d++)
            FilterChip(
              label: Text(weekdays[d - 1].substring(0, 3)),
              selected: days.contains(d),
              onSelected: (on) =>
                  setState(() => on ? days.add(d) : days.remove(d)),
            ),
        ]),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () async {
            final t = await pickTime(context, gym);
            if (t != null && mounted) setState(() => gym = t);
          },
          child: Text('Hora de gym: $gym'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () async {
            await widget.state.saveSchedule(days.toList(), gym);
            widget.onSaved?.call();
          },
          child: const Text('Guardar horario'),
        ),
      ]);
}

/// Ventana con una sola pregunta del Coach.
class CheckIn extends StatefulWidget {
  const CheckIn({super.key, required this.state, required this.pending});
  final AppState state;
  final Pending pending;

  @override
  State<CheckIn> createState() => _CheckInState();
}

class _CheckInState extends State<CheckIn> {
  final text = TextEditingController();
  String mood = 'Bien';

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Widget _field(String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
            controller: text,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
                hintText: hint, border: const OutlineInputBorder())),
      );

  Widget _gap(Widget w) =>
      Padding(padding: const EdgeInsets.only(top: 8), child: w);

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final List<Widget> body;
    switch (widget.pending.ask) {
      case Ask.schedule:
        body = [ScheduleForm(state: s)];
      case Ask.mood:
        body = [
          const Text('¿Cómo estás hoy?', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final m in moods)
                  ChoiceChip(
                      label: Text(m),
                      selected: mood == m,
                      onSelected: (_) => setState(() => mood = m)),
              ]),
          const SizedBox(height: 10),
          _field('Detalle (opcional)'),
          FilledButton(
              onPressed: () => s.setMood(mood, text.text),
              child: const Text('Confirmar')),
        ];
      case Ask.meal:
        final meal = widget.pending.meal!;
        final idea = s.mealSuggestion(meal);
        body = [
          Text('¿Qué comiste en tu ${meal.toLowerCase()}?',
              textAlign: TextAlign.center),
          const SizedBox(height: 10),
          _field('Escribe lo que comiste'),
          FilledButton(
              onPressed: () {
                final v = text.text.trim();
                if (v.isNotEmpty) s.logMeal(meal, v);
              },
              child: const Text('Registrar')),
          if (idea != null)
            _gap(OutlinedButton(
                onPressed: () => s.logMeal(meal, 'Comí lo sugerido: $idea'),
                child: const Text('Comí lo sugerido'))),
          TextButton(
              onPressed: () => s.logMeal(meal, 'Omitida'),
              child: const Text('No comí / omitir')),
        ];
      case Ask.gym:
        body = [
          Text('Tu hora de gym es a las ${s.gymTime}. ¿Vas hoy?',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () => s.answerGym('Voy'), child: const Text('Voy')),
          _gap(OutlinedButton(
              onPressed: () async {
                final t = await pickTime(context, s.gymTime);
                if (t != null) await s.answerGym('', time: t);
              },
              child: const Text('Cambiar la hora de hoy'))),
          TextButton(
              onPressed: () => s.answerGym('No puedo'),
              child: const Text('Hoy no puedo')),
        ];
      case Ask.result:
        body = [
          const Text('¿Cómo te fue en el gym?', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          _field('Pesos usados, molestias, cómo te sentiste…'),
          FilledButton(
              onPressed: () => s.setResult(
                  text.text.trim().isEmpty ? 'Bien' : text.text.trim()),
              child: const Text('Registrar')),
        ];
    }
    return NeonPanel(
      title: 'NOTIFICACIÓN',
      accent: red,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
    );
  }
}

/// Para responder dentro de la app si descartaste la notificación.
class Consult extends StatelessWidget {
  const Consult({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => HoloBackground(
        child: Scaffold(
          appBar: AppBar(backgroundColor: Colors.transparent),
          body: ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              final p = state.pending;
              return ListView(padding: const EdgeInsets.all(18), children: [
                if (p == null)
                  const NeonPanel(
                      title: 'REGISTRADO',
                      child: Text('Estás al día.', textAlign: TextAlign.center))
                else
                  CheckIn(
                      key: ValueKey('${p.ask}${p.meal}'),
                      state: state,
                      pending: p),
              ]);
            },
          ),
        ),
      );
}
