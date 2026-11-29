import 'package:flutter/material.dart';
import '../questions.dart';
import '../theme.dart';
import 'health_card.dart';

class Home extends StatelessWidget {
  const Home(
      {super.key,
      required this.profile,
      required this.onEdit,
      required this.onDelete});
  final Map<String, dynamic> profile;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar tus datos?'),
        content: const Text('Tendrás que responder las preguntas otra vez.'),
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
    if (ok == true) onDelete();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const Text('LEVEL UP', style: titleStyle),
            const SizedBox(height: 20),
            const HoloCore(level: 1),
            const SizedBox(height: 8),
            const Center(
                child: Text('Rango E',
                    style: TextStyle(color: blue, fontWeight: FontWeight.w700))),
            const SizedBox(height: 16),
            NeonPanel(
              accent: violet,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('COACH',
                        style: TextStyle(color: violet, letterSpacing: 3, fontSize: 11)),
                    const SizedBox(height: 6),
                    Text('¡Perfil listo, ${profile['nombre']}! Pronto empiezan tus misiones.',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
            ),
            const HealthCard(),
            const NeonPanel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PRÓXIMAS ETAPAS', style: TextStyle(color: violet, letterSpacing: 2)),
                    SizedBox(height: 8),
                    Text('• Entrenador con IA, rutinas y alimentación\n'
                        '• Música y zonas (gym, casa, trabajo)\n'
                        '• Galaxy Watch 7'),
                  ]),
            ),
            NeonPanel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TU PERFIL', style: TextStyle(color: blue, letterSpacing: 2)),
                    for (final q in questions.skip(1))
                      if (profile[q.id] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(q.label, style: const TextStyle(color: muted, fontSize: 12)),
                                Text(profile[q.id] is List
                                    ? (profile[q.id] as List).join(', ')
                                    : '${profile[q.id]}'),
                              ]),
                        ),
                  ]),
            ),
            FilledButton(onPressed: onEdit, child: const Text('Editar perfil')),
            TextButton(
                onPressed: () => _confirmDelete(context),
                child: const Text('Borrar mis datos')),
          ]),
        ),
      );
}
