import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// El perfil se guarda solo en el teléfono.
class Store {
  static const _key = 'perfil';

  static Future<Map<String, dynamic>?> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(Map<String, dynamic> data) async =>
      (await SharedPreferences.getInstance()).setString(_key, jsonEncode(data));

  static Future<String?> text(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);

  /// Guarda un texto; con null lo borra.
  static Future<void> setText(String key, String? value) async {
    final p = await SharedPreferences.getInstance();
    value == null ? await p.remove(key) : await p.setString(key, value);
  }

  /// Borra perfil, clave, plan y chat.
  static Future<void> clear() async =>
      (await SharedPreferences.getInstance()).clear();
}
