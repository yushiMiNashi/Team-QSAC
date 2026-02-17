import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class SyncService {
  static const String _cacheKey = 'cached_sales';
  static const String _queueKey = 'offline_actions';

  // 1. Generate a Unique ID
  static String generateId() => const Uuid().v4();

  // 2. Save an action (Insert, Update, Delete) to the "Waiting Room"
  static Future<void> addAction(String type, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> queue = prefs.getStringList(_queueKey) ?? [];
    queue.add(jsonEncode({'type': type, 'data': data}));
    await prefs.setStringList(_queueKey, queue);
  }

  // 3. Save the full list to the "Local Ledger" (Cache)
  static Future<void> saveToCache(List<dynamic> sales) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(sales));
  }

  // 4. Load the "Local Ledger"
  static Future<List<dynamic>> getCache() async {
    final prefs = await SharedPreferences.getInstance();
    String? data = prefs.getString(_cacheKey);
    return data != null ? jsonDecode(data) : [];
  }

  // 5. THE SYNC ENGINE: Runs when internet is back
  static Future<void> processQueue() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> queue = prefs.getStringList(_queueKey) ?? [];
    if (queue.isEmpty) return;

    final supabase = Supabase.instance.client;
    List<String> remaining = List.from(queue);

    for (String item in queue) {
      final task = jsonDecode(item);
      try {
        if (task['type'] == 'INSERT') {
          await supabase.from('sales').insert(task['data']);
        } else if (task['type'] == 'UPDATE') {
          await supabase
              .from('sales')
              .update(task['data'])
              .eq('id', task['data']['id']);
        } else if (task['type'] == 'DELETE') {
          await supabase.from('sales').delete().eq('id', task['data']['id']);
        }
        remaining.remove(item);
      } catch (e) {
        break;
      } // Stop if still offline
    }
    await prefs.setStringList(_queueKey, remaining);
  }
}
