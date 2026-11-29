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

  static Future<void> clear() async =>
      (await SharedPreferences.getInstance()).remove(_key);
}
