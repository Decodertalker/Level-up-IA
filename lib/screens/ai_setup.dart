import 'package:flutter/material.dart';
import '../ai.dart';
import '../store.dart';
import '../theme.dart';

class AiSetup extends StatefulWidget {
  const AiSetup({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<AiSetup> createState() => _AiSetupState();
}

class _AiSetupState extends State<AiSetup> {
  final field = TextEditingController();
  bool accepted = false;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = field.text.trim();
    if (key.isEmpty || !accepted) {
      setState(() => error = 'Pega tu clave y marca la casilla.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    await Store.setText('ia_clave', key);
    try {
      await Ai.ask(widget.profile, [
        {'role': 'user', 'text': 'Responde solo: listo'}
      ]);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      await Store.setText('ia_clave', null);
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => HoloBackground(
        child: Scaffold(
          appBar: AppBar(
              title: const Text('Activar IA'),
              backgroundColor: Colors.transparent),
          body: ListView(padding: const EdgeInsets.all(20), children: [
            const NeonPanel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('1. En el navegador abre:'),
                SelectableText('aistudio.google.com/apikey',
                    style: TextStyle(color: blue, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text('2. Crea una clave de API y cópiala.\n3. Pégala aquí.'),
              ]),
            ),
            TextField(
              controller: field,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                  labelText: 'Clave de API', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              value: accepted,
              onChanged: (v) => setState(() => accepted = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                  'Acepto enviar a Google mi perfil (sin nombre), mis datos de salud y mis mensajes. En el nivel gratuito Google puede usarlos para mejorar sus productos y revisores humanos pueden leerlos.',
                  style: TextStyle(fontSize: 13)),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: busy ? null : _save,
              child: Text(busy ? 'Probando…' : 'Activar'),
            ),
          ]),
        ),
      );
}
