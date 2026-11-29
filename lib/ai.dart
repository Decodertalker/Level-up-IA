import 'dart:async';
import 'dart:convert';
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
      {String extra = '', bool json = false}) async {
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
        for (final t in turns)
          {
            'role': t['role'],
            'parts': [
              {'text': t['text']}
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
            .timeout(const Duration(seconds: 90));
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
