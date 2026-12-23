import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Progress baca terakhir per user di device ini.
/// Format JSON: { mangaId: { chapter: int, page: int } }
class ProgressStore {
  static const _key = 'reading_progress_v1';

  static Future<Map<String, Map<String, int>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, Map<String, int>.from(v as Map)));
  }

  static Future<void> save(String mangaId, int chapter, int page) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await load();
    all[mangaId] = {'chapter': chapter, 'page': page};
    await prefs.setString(_key, jsonEncode(all));
  }
}
