import 'dart:convert';
import 'package:flutter/services.dart';

/// Funciones propias de Android: avisos y control de música.
class Native {
  static const _channel = MethodChannel('levelup/avisos');

  static Future<T?> _call<T>(String method, [Object? data]) async {
    try {
      return await _channel.invokeMethod<T>(method, data);
    } catch (_) {
      return null;
    }
  }

  static Future<void> music(String action) => _call<void>('musica', action);

  static Future<void> testNotice() => _call<void>('probar');

  static Future<void> answered(String date, List<int> ids) => _call<void>(
      'hechos', jsonEncode({'fecha': date, 'ids': ids}));

  /// Respuestas dadas desde las notificaciones (se entregan una sola vez).
  static Future<List<Map<String, dynamic>>> takeAnswers() async {
    final raw = await _call<String>('respuestas');
    if (raw == null) return [];
    try {
      return [
        for (final a in jsonDecode(raw) as List)
          Map<String, dynamic>.from(a as Map)
      ];
    } catch (_) {
      return [];
    }
  }
}
