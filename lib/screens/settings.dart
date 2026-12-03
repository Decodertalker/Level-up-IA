import 'package:flutter/material.dart';
import '../native.dart';
import '../questions.dart';
import '../state.dart';
import '../theme.dart';
import 'ai_setup.dart';
import 'checkin.dart';

/// Perfil, horario, notas y datos (fuera de la pantalla principal).
class Settings extends StatefulWidget {
  const Settings(
      {super.key,
      required this.state,
      required this.onEdit,
      required this.onDelete});
  final AppState state;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  late final notes = TextEditingController(text: widget.state.notes);

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  void _say(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar tus datos?'),
        content: const Text('Se borran perfil, historial, nivel y clave.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.pop(context);
      widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.state.profile;
    return HoloBackground(
      child: Scaffold(
        appBar: AppBar(
            title: const Text('Ajustes'), backgroundColor: Colors.transparent),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NeonPanel(
                title: 'HORARIO',
                child: ScheduleForm(
                    state: widget.state,
                    onSaved: () => _say('Horario guardado'))),
            NeonPanel(
              title: 'MEMORIA DEL COACH',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  controller: notes,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                      hintText: 'Lo que debe recordar siempre: gustos, límites, horarios…',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                FilledButton(
                    onPressed: () async {
                      await widget.state.saveNotes(notes.text);
                      if (mounted) _say('Anotado');
                    },
                    child: const Text('Guardar')),
              ]),
            ),
            NeonPanel(
              child: ExpansionTile(
                title: const Text('Mi perfil'),
                shape: const Border(),
                collapsedShape: const Border(),
                children: [
                  for (final q in questions)
                    if (profile[q.id] != null)
                      ListTile(
                        dense: true,
                        title: Text(q.label,
                            style: const TextStyle(color: muted, fontSize: 12)),
                        subtitle: Text(profile[q.id] is List
                            ? (profile[q.id] as List).join(', ')
                            : '${profile[q.id]}'),
                      ),
                  OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onEdit();
                      },
                      child: const Text('Editar perfil')),
                ],
              ),
            ),
            OutlinedButton(
                onPressed: () async {
                  await Native.testNotice();
                  _say('Revisa tus notificaciones');
                },
                child: const Text('Probar notificación')),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final ok = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => AiSetup(profile: profile)));
                if (ok == true) await widget.state.load();
              },
              child: const Text('Clave de la IA'),
            ),
            TextButton(onPressed: _delete, child: const Text('Borrar mis datos')),
          ]),
        ),
      ),
    );
  }
}
