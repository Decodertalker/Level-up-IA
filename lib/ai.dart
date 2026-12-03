import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'questions.dart';
import 'store.dart';

/// Datos de salud leídos en esta sesión (nombre -> valor).
class HealthSnapshot {
  static Map<String, String> values = {};
  static Map<String, num> numbers = {};
  static final loaded = Completer<void>();
  static void update(Map<String, String> data, Map<String, num> raw) {
    values = data;
    numbers = raw;
    if (!loaded.isCompleted) loaded.complete();
  }
}

class AiError implements Exception {
  AiError(this.message);
  final String message;
  @override
  String toString() => message;
}

class Ai {
  /// Se prueba en orden si un modelo no está disponible o llegó a su límite.
  static const models = [
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
  ];

  static String _context(Map<String, dynamic> profile) {
    final b = StringBuffer()
      ..writeln('Eres el Coach de la app Level Up, un entrenador personal.')
      ..writeln('Hablas en español, con estilo enérgico, directo y respetuoso, sin insultos.')
      ..writeln('Escribe texto simple para leer en un teléfono: sin tablas, sin asteriscos ni #. Usa líneas cortas y guiones.')
      ..writeln('Reglas de seguridad:')
      ..writeln('- No diagnosticas ni recetas medicamentos. No sustituyes a un médico o nutricionista.')
      ..writeln('- Ante dolor en el pecho, falta de aire, desmayo, golpe en la cabeza, dolor fuerte o fiebre alta o persistente, indica buscar atención médica y no entrenar.')
      ..writeln('- Con enfermedad, golpe o dolor, baja la carga o indica descanso, y vuelve de forma gradual.')
      ..writeln('- No propongas dietas extremas, ayunos prolongados ni pérdidas de peso rápidas.')
      ..writeln('- Si el ánimo bajo es intenso o persiste, anima a hablar con un profesional o alguien de confianza. Si hay riesgo de hacerse daño, pide buscar ayuda de emergencia ya.')
      ..writeln('- Usa alimentos comunes y accesibles en Nicaragua.')
      ..writeln('- No inventes datos. Si falta un dato, dilo.')
      ..writeln()
      ..writeln('Perfil del usuario:');
    // El nombre no se envía.
    for (final q in questions.skip(1)) {
      final v = profile[q.id];
      if (v != null) {
        b.writeln('- ${q.label}: ${v is List ? v.join(', ') : v}');
      }
    }
    if (HealthSnapshot.values.isNotEmpty) {
      b.writeln('Datos recientes de Samsung Health:');
      HealthSnapshot.values.forEach((k, v) => b.writeln('- $k: $v'));
    } else {
      b.writeln('No hay datos recientes de Samsung Health.');
    }
    b.writeln('Fecha y hora actual: ${DateTime.now()}');
    return b.toString();
  }

  /// [turns] alterna usuario y modelo, y termina con el usuario.
  static Future<String> ask(
      Map<String, dynamic> profile, List<Map<String, String>> turns,
      {String extra = '',
      bool json = false,
      Map<String, dynamic>? media}) async {
    final key = await Store.text('ia_clave');
    if (key == null) throw AiError('Primero activa la IA con tu clave.');
    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': '${_context(profile)}\n$extra'}
        ]
      },
      if (json) 'generationConfig': {'responseMimeType': 'application/json'},
      'contents': [
        for (var i = 0; i < turns.length; i++)
          {
            'role': turns[i]['role'],
            'parts': [
              if (media != null && i == turns.length - 1) media,
              {'text': turns[i]['text']}
            ]
          }
      ],
    });

    var problem = 'La IA no respondió.';
    for (final model in models) {
      final http.Response r;
      try {
        r = await http
            .post(
                Uri.https('generativelanguage.googleapis.com',
                    '/v1beta/models/$model:generateContent'),
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': key,
                },
                body: body)
            .timeout(Duration(seconds: media == null ? 90 : 180));
      } on TimeoutException {
        throw AiError('La IA tardó demasiado. Intenta otra vez.');
      } catch (_) {
        throw AiError('Sin conexión. Revisa tu Internet.');
      }
      if (r.statusCode == 200) return _text(utf8.decode(r.bodyBytes));
      var detail = '';
      try {
        detail = '${jsonDecode(utf8.decode(r.bodyBytes))['error']['message']}';
      } catch (_) {}
      if (r.statusCode == 429) {
        problem = 'Llegaste al límite gratuito. Intenta más tarde.';
      } else if (r.statusCode == 404 || r.statusCode >= 500) {
        problem = 'El servicio no está disponible (${r.statusCode}). $detail';
      } else {
        throw AiError('Google rechazó la solicitud (${r.statusCode}). $detail');
      }
    }
    throw AiError(problem);
  }

  static const _host = 'generativelanguage.googleapis.com';

  /// Sube un video a Google para que la IA lo vea. Devuelve (nombre, parte).
  static Future<(String, Map<String, dynamic>)> upload(
      File file, String mime) async {
    final key = await Store.text('ia_clave');
    if (key == null) throw AiError('Primero activa la IA con tu clave.');
    try {
      final length = await file.length();
      final start = await http
          .post(Uri.https(_host, '/upload/v1beta/files'),
              headers: {
                'x-goog-api-key': key,
                'X-Goog-Upload-Protocol': 'resumable',
                'X-Goog-Upload-Command': 'start',
                'X-Goog-Upload-Header-Content-Length': '$length',
                'X-Goog-Upload-Header-Content-Type': mime,
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'file': {'display_name': 'ejercicio'}
              }))
          .timeout(const Duration(seconds: 60));
      final url = start.headers['x-goog-upload-url'];
      if (url == null) {
        throw AiError('No se pudo iniciar la subida (${start.statusCode}).');
      }
      final sent = await http
          .post(Uri.parse(url),
              headers: {
                'X-Goog-Upload-Offset': '0',
                'X-Goog-Upload-Command': 'upload, finalize',
              },
              body: await file.readAsBytes())
          .timeout(const Duration(minutes: 5));
      if (sent.statusCode != 200) {
        throw AiError('Falló la subida (${sent.statusCode}).');
      }
      var info = jsonDecode(sent.body)['file'] as Map<String, dynamic>;
      final name = info['name'] as String;
      for (var i = 0; i < 45 && info['state'] == 'PROCESSING'; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        final r = await http.get(Uri.https(_host, '/v1beta/$name'),
            headers: {'x-goog-api-key': key});
        info = jsonDecode(r.body) as Map<String, dynamic>;
      }
      if (info['state'] != 'ACTIVE') {
        await remove(name);
        throw AiError('Google no pudo procesar el video.');
      }
      return (
        name,
        <String, dynamic>{
          'fileData': {'mimeType': mime, 'fileUri': info['uri']}
        }
      );
    } on AiError {
      rethrow;
    } catch (_) {
      throw AiError('No se pudo subir el video. Revisa tu Internet.');
    }
  }

  /// Borra el video de Google al terminar.
  static Future<void> remove(String name) async {
    final key = await Store.text('ia_clave');
    if (key == null) return;
    try {
      await http.delete(Uri.https(_host, '/v1beta/$name'),
          headers: {'x-goog-api-key': key});
    } catch (_) {
      // Google lo elimina solo a los dos días.
    }
  }

  static String _text(String raw) {
    try {
      final parts =
          jsonDecode(raw)['candidates'][0]['content']['parts'] as List;
      final text = parts
          .where((p) => p['thought'] != true && p['text'] != null)
          .map((p) => p['text'] as String)
          .join()
          .replaceAll('**', '')
          .trim();
      if (text.isNotEmpty) return text;
    } catch (_) {}
    throw AiError('La IA devolvió una respuesta vacía. Intenta otra vez.');
  }
}
