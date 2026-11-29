import 'dart:convert';
import 'package:flutter/services.dart';

/// Avisos diarios del Coach (los programa Android).
class Reminders {
  static const _channel = MethodChannel('levelup/avisos');

  static Future<void> schedule(List<int> trainDays, String gym) async {
    const all = [1, 2, 3, 4, 5, 6, 7];
    final parts = gym.split(':');
    final g = int.parse(parts[0]) * 60 + int.parse(parts[1]);
    Map<String, dynamic> item(
            int id, int minutes, List<int> days, String text) =>
        {
          'id': id,
          'hora': (minutes % 1440) ~/ 60,
          'minuto': minutes % 60,
          'dias': days,
          'texto': text,
        };
    final list = [
      item(1, 6 * 60 + 30, all, '¿Cómo amaneciste? Prepara tu misión del día.'),
      item(2, 8 * 60, all, '¿Qué desayunaste?'),
      item(3, 12 * 60 + 45, all, '¿Qué almorzaste?'),
      item(4, 19 * 60 + 45, all, '¿Qué cenaste?'),
      if (trainDays.isNotEmpty) ...[
        item(5, (g - 45).clamp(0, 1439), trainDays, 'Tu hora de gym es a las $gym. ¿Vas hoy?'),
        item(6, (g + 90).clamp(0, 1439), trainDays, '¿Cómo te fue en el gym?'),
      ],
    ];
    try {
      await _channel.invokeMethod<void>('programar', jsonEncode(list));
    } catch (_) {
      // Sin canal nativo no hay avisos; la app sigue funcionando.
    }
  }
}
