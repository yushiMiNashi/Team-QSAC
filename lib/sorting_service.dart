import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
// import 'notification_service.dart';
// import 'package:easy_localization/easy_localization.dart';

// ======================================================
// 1. DATA MODEL CLASS (Unchanged Structure)
// ======================================================

class SortingSession {
  final int id; // The Database Primary Key (int8)
  final String batchLabel; // The 'batch_id' column (text)
  final String status;
  final String? filename;
  final DateTime timestamp;
  final int targetGoodCount;
  final int targetLowCount;
  final double targetGoodWeight;
  final double targetLowWeight;
  final double marketPriceAtTimeOfSorting;
  // Convert grams to kg by dividing by 1000
  double get estimatedTotalValue =>
      (currentGoodWeight / 1000.0) * marketPriceAtTimeOfSorting;

  // These stay for UI compatibility
  int currentGoodCount;
  int currentLowCount;
  double currentGoodWeight;
  double currentLowWeight;
  bool isInProcess;

  SortingSession({
    required this.id,
    required this.batchLabel,
    required this.status,
    required this.filename,
    required this.timestamp,
    required this.targetGoodCount,
    required this.targetLowCount,
    required this.targetGoodWeight,
    required this.targetLowWeight,
    required this.marketPriceAtTimeOfSorting,
    this.isInProcess = false,
    this.currentGoodCount = 0,
    this.currentLowCount = 0,
    this.currentGoodWeight = 0.0,
    this.currentLowWeight = 0.0,
  });

  factory SortingSession.fromSupabase(Map<String, dynamic> json) {
    return SortingSession(
      id: json['id'] as int, // This is the 'int8' column from your image
      // Change this line in sorting_service.dart
      batchLabel: json['batch_id'] ?? "Batch #${json['id']}",
      status: json['status'] ?? 'completed',
      filename: json['filename'],
      timestamp: DateTime.parse(json['created_at']),
      targetGoodCount: json['good_count'] ?? 0,
      targetLowCount: json['bad_count'] ?? 0,
      targetGoodWeight:
          double.tryParse(json['weight_good_total']?.toString() ?? '0.0') ??
              0.0,
      targetLowWeight:
          double.tryParse(json['weight_bad_total']?.toString() ?? '0.0') ?? 0.0,

      // Read the locked price from the database row
      marketPriceAtTimeOfSorting: (json['price_at_session'] ?? 0.0).toDouble(),

      isInProcess: json['status'] == 'sorting',
      currentGoodCount: json['good_count'] ?? 0,
      currentLowCount: json['bad_count'] ?? 0,
      currentGoodWeight: (json['weight_good_total'] ?? 0.0).toDouble(),
      currentLowWeight:
          double.tryParse(json['weight_bad_total']?.toString() ?? '0.0') ?? 0.0,
    );
  }
}

// ======================================================
// 2. SERVICE CLASS (Now Connected to Supabase)
// ======================================================

class SortingService with ChangeNotifier {
  SortingService._();
  static final SortingService instance = SortingService._();
  final supabase = Supabase.instance.client;

  final List<SortingSession> sessions = [];
  StreamSubscription? _subscription;
  StreamSubscription? _summarySubscription;

  // --- Initialization ---
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final String? deviceId = prefs.getString('connected_device_id');

    if (deviceId != null && deviceId.isNotEmpty) {
      _startSupabaseStream(deviceId);
    } else {
      sessions.clear();
      notifyListeners();
    }
  }

  Future<void> updateMarketPrice(double newPrice) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString('connected_device_id');

      if (deviceId == null) {
        throw Exception("No device connected");
      }

      await supabase.from('market_prices').insert({
        'device_id': deviceId,
        'price_per_kg': newPrice,
      });

      print("Market price updated in Supabase: $newPrice");
    } catch (e) {
      print("Error updating market price: $e");
      rethrow;
    }
  }

  // --- THE FIXED START METHOD (Uncommented and simplified) ---
  // Future<void> startNewSortingSession() async {
  //   final prefs = await SharedPreferences.getInstance();
  //   final String? deviceId = prefs.getString('connected_device_id');
  //   final currentPriceString = prefs.getString('market_price') ?? "0.0";
  //   final double currentPrice = double.tryParse(currentPriceString) ?? 0.0;

  //   if (deviceId == null) return;

  //   // We just insert to trigger the device; the stream handles the rest
  //   final response = await supabase.from('batch_weights').insert({
  //     'device_id': deviceId,
  //     'status': 'sorting',
  //     'good_count': 0,
  //     'bad_count': 0,
  //     'weight_good_total': 0.0,
  //     'weight_bad_total': 0.0,
  //     'price_at_session': currentPrice,
  //   })
  //       .select()
  //       .single();

  //   // This ensures the live count starts updating immediately!
  //   listenToActiveCounts(response['id'].toString());
  // }

  // --- THE FIXED DELETE METHOD ---
  // Changed to allow labelId to be optional so your logs.dart doesn't crash
  // --- THE FIXED DELETE METHOD ---
  Future<void> deleteSession(int internalId, [String? labelId]) async {
    try {
      // 1. Remove it from the local list IMMEDIATELY for instant UI feedback
      sessions.removeWhere((s) => s.id == internalId);
      notifyListeners();

      // 2. Delete the main record from Supabase
      await supabase.from('batch_weights').delete().eq('id', internalId);

      // 3. Clear the live summary if we have the label
      if (labelId != null) {
        await supabase
            .from('live_batch_summary')
            .delete()
            .eq('batch_id', labelId);
      }

      // 4. Cleanup any images associated with this batch (Optional but recommended)
      final String imagePrefix =
          labelId ?? internalId.toString(); // Use the label if available
      final List<String> filesToDelete = [
        "${imagePrefix}_good.jpg",
        "${imagePrefix}_bad.jpg"
      ];
      await supabase.storage.from('images').remove(filesToDelete);

      print("Session $internalId deleted successfully.");
    } catch (e) {
      print("Error during deletion: $e");
      // If it fails, you might want to call init() to refresh the list from DB
      init();
    }
  }

  void listenToActiveCounts(String id) {
    // Change parameter name to 'id' for clarity
    _summarySubscription?.cancel();

    _summarySubscription = supabase
        .from('cacao_images')
        .stream(primaryKey: ['id'])
        .eq('batch_id', id)
        .listen((List<Map<String, dynamic>> data) {
          // Find session by the numeric 'id'
          final index = sessions.indexWhere((s) => s.id.toString() == id);

          if (index != -1) {
            int good = 0;
            int bad = 0;
            for (var row in data) {
              if (row['classification'] == 'good')
                good++;
              else if (row['classification'] == 'bad') bad++;
            }

            sessions[index].currentGoodCount = good;
            sessions[index].currentLowCount = bad;

            // Force the UI to refresh
            notifyListeners();
          }
        });
  }

  void _startSupabaseStream(String deviceId) {
    _subscription?.cancel();
    _subscription = supabase
        .from('batch_weights')
        .stream(primaryKey: ['id'])
        .eq('device_id', deviceId)
        .order('created_at', ascending: false)
        .listen((List<Map<String, dynamic>> data) {
          if (data.isEmpty) return;

          for (var row in data) {
            final int remoteId = row['id'] as int;

            // 1. Check if we already have this session in our local list
            final index = sessions.indexWhere((s) => s.id == remoteId);

            if (index != -1) {
              // 2. UPDATE: If it exists, update its data without removing it
              // This prevents "flickering" or scroll jumps
              final updatedSession = SortingSession.fromSupabase(row);

              // Preserve the counts being tracked by the other stream
              updatedSession.currentGoodCount =
                  sessions[index].currentGoodCount;
              updatedSession.currentLowCount = sessions[index].currentLowCount;

              sessions[index] = updatedSession;
            } else {
              // 3. ADD: If it's a brand new session (like a new batch started), add it
              sessions.add(SortingSession.fromSupabase(row));

              // Sort them again by date to keep the order correct
              sessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
            }
          }

          // 4. Handles 'sorting' status logic for the active counter
          final newestRow = data.first;
          if (newestRow['status'] == 'sorting') {
            listenToActiveCounts(newestRow['id'].toString());
          } else if (newestRow['status'] == 'completed') {
            _summarySubscription?.cancel();
            _summarySubscription = null;
          }

          notifyListeners();
        });
  }

  Future<void> _finalizeSessionLocally(
      String sessionId, int good, int bad) async {
    _summarySubscription?.cancel();
    print("🏁 Sorting finished.");
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _summarySubscription?.cancel();
    super.dispose();
  }
}
