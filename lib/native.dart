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

  /// Manda el estado del día al reloj.
  static Future<void> wear(String json) => _call<void>('reloj', json);

  /// Series que marcaste desde el reloj (se entregan una sola vez).
  static Future<List<Map<String, dynamic>>> takeWatchEvents() async {
    final raw = await _call<String>('eventos');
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

  static Future<bool> musicAccess() async => await _call<bool>('accesoMusica') ?? false;
  static Future<void> openAccess() => _call<void>('abrirAcceso');
  static Future<void> openAppSettings() => _call<void>('abrirAjustesApp');
  static Future<void> open(String url) => _call<void>('abrir', url);

  /// Canción que suena ahora: {t, a, p}.
  static Future<Map<String, dynamic>> musicNow() async {
    try {
      final raw = await _call<String>('musicaActual');
      return Map<String, dynamic>.from(jsonDecode(raw ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  static Future<List<Map<String, dynamic>>> musicLog() async {
    try {
      final raw = await _call<String>('musicaLog');
      return [
        for (final a in jsonDecode(raw ?? '[]') as List)
          Map<String, dynamic>.from(a as Map)
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<String> musicSummary() async =>
      await _call<String>('musicaResumen') ?? '';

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
