import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../ai.dart';
import '../state.dart';
import '../store.dart';
import '../theme.dart';

/// Evalúa comida (foto) y técnica de ejercicio (video).
class CameraCoach extends StatefulWidget {
  const CameraCoach({super.key, required this.state});
  final AppState state;

  @override
  State<CameraCoach> createState() => _CameraCoachState();
}

class _CameraCoachState extends State<CameraCoach> {
  final exercise = TextEditingController();
  File? photo;
  String? result;
  String? error;
  String? status;
  bool food = true;

  @override
  void dispose() {
    exercise.dispose();
    super.dispose();
  }

  Future<bool> _consent() async {
    if (await Store.text('camara_ok') != null) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Antes de usar la cámara'),
        content: const Text(
            'Tus fotos y videos (con su sonido) se envían a Google para analizarlos. En el nivel gratuito puede usarlos para mejorar sus productos y revisores humanos pueden verlos. Evita grabar a otras personas, documentos o cosas privadas.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Acepto')),
        ],
      ),
    );
    if (ok == true) await Store.setText('camara_ok', 'si');
    return ok == true;
  }

  Future<void> _run(bool isFood, ImageSource source) async {
    if (status != null || !await _consent()) return;
    String? uploaded;
    try {
      final picker = ImagePicker();
      final file = isFood
          ? await picker.pickImage(
              source: source, maxWidth: 1280, imageQuality: 80)
          : await picker.pickVideo(
              source: source, maxDuration: const Duration(seconds: 20));
      if (file == null || !mounted) return;
      setState(() {
        food = isFood;
        photo = isFood ? File(file.path) : null;
        result = null;
        error = null;
        status = isFood ? 'Analizando tu comida…' : 'Subiendo el video…';
      });
      final Map<String, dynamic> media;
      final String question;
      if (isFood) {
        media = {
          'inlineData': {
            'mimeType': 'image/jpeg',
            'data': base64Encode(await file.readAsBytes())
          }
        };
        question =
            'Mira la foto de lo que voy a comer. Di qué alimentos ves, la porción aproximada, un rango estimado de calorías y proteína, si encaja con mi plan y un ajuste concreto. Aclara que es una estimación. Si no es comida o no se ve bien, dilo. Breve.';
      } else {
        if (await File(file.path).length() > 200 * 1024 * 1024) {
          throw AiError('El video es muy pesado. Graba uno más corto.');
        }
        final mime = file.path.toLowerCase().endsWith('.webm')
            ? 'video/webm'
            : 'video/mp4';
        final (name, part) = await Ai.upload(File(file.path), mime);
        uploaded = name;
        media = part;
        final label = exercise.text.trim();
        question =
            'Revisa mi técnica en este video${label.isEmpty ? '' : ' de $label'}. Di qué ejercicio ves, qué hago bien, hasta 3 correcciones concretas y cualquier riesgo. Comenta solo lo que se ve; si el ángulo no permite evaluarlo, dilo y explica cómo grabarlo. Breve.';
        if (mounted) setState(() => status = 'Analizando tu técnica…');
      }
      final answer = await Ai.ask(
          widget.state.profile,
          [
            {'role': 'user', 'text': question}
          ],
          extra: widget.state.summary(),
          media: media);
      if (mounted) setState(() => result = answer);
    } on AiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = 'No se pudo usar la cámara: $e');
    } finally {
      if (uploaded != null) await Ai.remove(uploaded);
      if (mounted) setState(() => status = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = status != null;
    return HoloBackground(
      child: Scaffold(
        appBar: AppBar(
            title: const Text('Cámara'), backgroundColor: Colors.transparent),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          NeonPanel(
            title: 'MI COMIDA',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton.icon(
                  onPressed:
                      busy ? null : () => _run(true, ImageSource.camera),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Tomar foto')),
              TextButton(
                  onPressed:
                      busy ? null : () => _run(true, ImageSource.gallery),
                  child: const Text('Elegir de la galería')),
            ]),
          ),
          NeonPanel(
            title: 'MI TÉCNICA',
            accent: red,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                  controller: exercise,
                  decoration: const InputDecoration(
                      hintText: '¿Qué ejercicio? (opcional)')),
              const SizedBox(height: 10),
              const Text(
                  'Graba de lado, cuerpo completo, 10 a 20 segundos. Apoya el teléfono en un lugar firme.',
                  style: TextStyle(color: muted, fontSize: 12)),
              const SizedBox(height: 10),
              FilledButton.icon(
                  onPressed:
                      busy ? null : () => _run(false, ImageSource.camera),
                  icon: const Icon(Icons.videocam),
                  label: const Text('Grabar video')),
              TextButton(
                  onPressed:
                      busy ? null : () => _run(false, ImageSource.gallery),
                  child: const Text('Elegir un video')),
            ]),
          ),
          if (busy) ...[
            Text(status!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
          if (photo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Image.file(photo!, height: 200, fit: BoxFit.cover),
            ),
          if (result != null) ...[
            NeonPanel(title: 'EVALUACIÓN', child: SelectableText(result!)),
            if (food)
              Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                for (final m in meals)
                  OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44)),
                      onPressed: () async {
                        final text = result!.replaceAll('\n', ' ');
                        await widget.state.logMeal(m,
                            'Foto evaluada: ${text.length > 300 ? text.substring(0, 300) : text}');
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Text('Registrar $m')),
              ]),
          ],
        ]),
      ),
    );
  }
}
