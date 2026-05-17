import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'dart:convert';
import 'inventory_service.dart';

// ======================================================
// 1. DATA MODEL CLASS (Unchanged Structure)
// ======================================================

class SortingSession {

double get estimatedGoodValue =>
      (currentGoodWeight / 1000.0) * priceGoodAtSession;

  double get estimatedLowValue =>
      (currentLowWeight / 1000.0) * priceBadAtSession;

  // Kept for backward compatibility with total calculations
  double get estimatedTotalValue => estimatedGoodValue + estimatedLowValue;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'batch_id': batchLabel,
      'status': status,
      'filename': filename,
      'created_at': timestamp.toIso8601String(),
      'good_count': currentGoodCount,
      'bad_count': currentLowCount,
      'weight_good_total': currentGoodWeight,
      'weight_bad_total': currentLowWeight,
      'price_at_session': marketPriceAtTimeOfSorting,
      'price_good_at_session': priceGoodAtSession, // Added
      'price_bad_at_session': priceBadAtSession,
    };
  }

  factory SortingSession.fromJson(Map<String, dynamic> json) {
    return SortingSession.fromSupabase(json);
  }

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
  final String _cacheKey = 'cached_sorting_sessions';

  // ADD THESE TWO NEW FIELDS
  final double priceGoodAtSession;
  final double priceBadAtSession;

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
    required this.priceGoodAtSession, // Added
    required this.priceBadAtSession, // Added
    this.isInProcess = false,
    this.currentGoodCount = 0,
    this.currentLowCount = 0,
    this.currentGoodWeight = 0.0,
    this.currentLowWeight = 0.0,
  });

  factory SortingSession.fromSupabase(Map<String, dynamic> json) {
    // Helper to parse weights safely
    double parseWeight(dynamic value) =>
        double.tryParse(value?.toString() ?? '0.0') ?? 0.0;

    final double baseBackupPrice = (json['price_at_session'] ?? 0.0).toDouble();

    return SortingSession(
      id: json['id'] as int,
      batchLabel: json['batch_id'] ?? "Batch #${json['id']}",
      status: json['status'] ?? 'completed',
      filename: json['filename'],
      timestamp: DateTime.parse(json['created_at']).toLocal(),

      // --- Counts ---
      targetGoodCount: json['good_count'] ?? 0,
      targetLowCount: json['bad_count'] ?? 0,
      currentGoodCount: json['good_count'] ?? 0,
      currentLowCount: json['bad_count'] ?? 0,

      // --- Weights (Required Arguments Fixed) ---
      targetGoodWeight: parseWeight(json['weight_good_total']),
      targetLowWeight: parseWeight(json['weight_bad_total']),
      currentGoodWeight: parseWeight(json['weight_good_total']),
      currentLowWeight: parseWeight(json['weight_bad_total']),

      // --- Metadata ---
      marketPriceAtTimeOfSorting: (json['price_at_session'] ?? 0.0).toDouble(),

      priceGoodAtSession: json['price_good_at_session'] != null
          ? (json['price_good_at_session'] as num).toDouble()
          : baseBackupPrice,
      priceBadAtSession: json['price_bad_at_session'] != null
          ? (json['price_bad_at_session'] as num).toDouble()
          : baseBackupPrice,

      isInProcess: json['status'] == 'sorting',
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
  String? _lastStatus;

  final Set<String> _loggedBatchRefs = {};

  static const String _cacheKey = 'cached_sorting_sessions';

  final List<SortingSession> sessions = [];
  StreamSubscription? _subscription;
  StreamSubscription? _summarySubscription;

  Future<void> _saveToCache() async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedData = jsonEncode(
      sessions.map((s) => s.toJson()).toList(),
    );
    await prefs.setString(_cacheKey, encodedData);
  }

  Future<void> _loadFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    final String? cachedData = prefs.getString(_cacheKey);

    if (cachedData != null) {
      final List<dynamic> decodedData = jsonDecode(cachedData);
      sessions.clear();
      sessions.addAll(
        decodedData.map((item) => SortingSession.fromJson(item)).toList(),
      );
      notifyListeners(); // Tell the UI to show the cached data immediately
    }
  }

  // --- Initialization ---
  Future<void> init() async {
    await _loadFromCache();
    final prefs = await SharedPreferences.getInstance();
    final String? deviceId = prefs.getString('connected_device_id');

    if (deviceId != null && deviceId.isNotEmpty) {
      _startSupabaseStream(deviceId);
    } else {
      sessions.clear();
      notifyListeners();
    }
  }

  Future<void> updateMarketPrices(double goodPrice, double badPrice) async {
    final supabase = Supabase.instance.client;
    try {
      final prefs = await SharedPreferences.getInstance();
      final deviceId = prefs.getString('connected_device_id');

      print("DEBUG: Retreived Device ID from storage: '$deviceId'");

      if (deviceId == null) {
        print("DEBUG ERROR: Cannot sync because deviceId is null!");
        throw Exception("No device connected");
      }

      print(
          "DEBUG: Sending payload to Supabase: price_good=$goodPrice, price_bad=$badPrice");

      // Attempting the cloud insert row transaction
      final response = await supabase.from('market_prices').insert({
        'device_id': deviceId,
        'price_good': goodPrice,
        'price_bad': badPrice,
      }).select(); // .select() forces Supabase to return the newly created row data

      print(
          "DEBUG SUCCESS: New row created successfully! Data returned: $response");
    } catch (e) {
      print("DEBUG ERROR: Exception caught in updateMarketPrices: $e");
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
  Future<void> deleteSession(int internalId) async {
    try {
      final sessionIndex = sessions.indexWhere((s) => s.id == internalId);
      if (sessionIndex == -1) {
        print("❌ Session $internalId not found in local list!");
        return;
      }
      final session = sessions[sessionIndex];
      final String batchRef = 'batch_$internalId';

      print("🗑️ Deleting session $internalId...");
      await supabase.from('batch_weights').delete().eq('id', internalId);
      print("✅ Deleted from Supabase");

      final existing = await supabase
          .from('bean_inventory_logs')
          .select('id')
          .eq('reference_id', batchRef)
          .limit(1)
          .maybeSingle();
      print("🔍 Inventory log exists: ${existing != null}");

      if (existing != null) {
        if (session.currentGoodWeight > 0) {
          await InventoryService.instance.addInventoryLog(
            grade: 'good',
            weightChange: -(session.currentGoodWeight / 1000.0),
            actionType: 'sorting_reversal',
            referenceId: 'reversal_$batchRef',
          );
        }
        if (session.currentLowWeight > 0) {
          await InventoryService.instance.addInventoryLog(
            grade: 'low',
            weightChange: -(session.currentLowWeight / 1000.0),
            actionType: 'sorting_reversal',
            referenceId: 'reversal_$batchRef',
          );
        }
      }

      sessions.removeWhere((s) => s.id == internalId);
      print("✅ Removed from local list. Count: ${sessions.length}");
      await _saveToCache();
      notifyListeners();
      print("✅ notifyListeners called");
    } catch (e, stackTrace) {
      print("❌ Delete failed! Error: $e");
      print("📋 Stack: $stackTrace");
      // ❌ Removed init() — it was restoring deleted data!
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
        .listen((List<Map<String, dynamic>> data) async {

          
          if (data.isEmpty) return;

          final newestBatch = data.first;
          final String currentStatus = newestBatch['status'];

          // Status change notifications
          if (_lastStatus != null && currentStatus != _lastStatus) {
            if (currentStatus == 'sorting') {
              _sendLocalNotification(
                  "notif_started_title".tr(), "notif_started_body".tr(), false);
            } else if (currentStatus == 'completed') {
              _sendLocalNotification("notif_complete_title".tr(),
                  "notif_complete_body".tr(), true);
            } else if (currentStatus == 'synced') {
              NotificationService.instance.showSortingFinishedNotification(
                title: "notif_sync_title".tr(),
                body: "notif_sync_body".tr(),
              );
            }
          }
          _lastStatus = currentStatus;

          // Sync sessions list
          for (var row in data) {
            final int remoteId = row['id'] as int;
            final index = sessions.indexWhere((s) => s.id == remoteId);

            if (index != -1) {
              final updatedSession = SortingSession.fromSupabase(row);
              if (row['status'] != 'sorting') {
                updatedSession.currentGoodCount = row['good_count'] ?? 0;
                updatedSession.currentLowCount = row['bad_count'] ?? 0;
              } else {
                updatedSession.currentGoodCount =
                    sessions[index].currentGoodCount;
                updatedSession.currentLowCount =
                    sessions[index].currentLowCount;
              }
              sessions[index] = updatedSession;
            } else {
              sessions.add(SortingSession.fromSupabase(row));
            }
          }
          notifyListeners();

          // Handle active sorting counter or completed inventory log
          final newestRow = data.first;
          if (newestRow['status'] == 'sorting') {
            listenToActiveCounts(newestRow['id'].toString());
          } else if (newestRow['status'] == 'completed') {
            _summarySubscription?.cancel();
            _summarySubscription = null;

            final String batchRef = 'batch_${newestBatch['id']}';

            // ✅ Skip entirely if already logged in this app session
            if (!_loggedBatchRefs.contains(batchRef)) {
              final double goodKg = (double.tryParse(
                          newestBatch['weight_good_total']?.toString() ??
                              '0') ??
                      0.0) /
                  1000.0;
              final double lowKg = (double.tryParse(
                          newestBatch['weight_bad_total']?.toString() ?? '0') ??
                      0.0) /
                  1000.0;

              // ✅ Still check DB for cross-session safety (app restarts, etc.)
              final existing = await supabase
                  .from('bean_inventory_logs')
                  .select('id')
                  .eq('reference_id', batchRef)
                  .limit(1)
                  .maybeSingle();

              if (existing == null) {
                if (goodKg > 0) {
                  await InventoryService.instance.addInventoryLog(
                    grade: 'good',
                    weightChange: goodKg,
                    actionType: 'sorting_addition',
                    referenceId: batchRef,
                  );
                }
                if (lowKg > 0) {
                  await InventoryService.instance.addInventoryLog(
                    grade: 'low',
                    weightChange: lowKg,
                    actionType: 'sorting_addition',
                    referenceId: batchRef,
                  );
                }
              }

              // ✅ Mark as logged regardless (even if DB already had it)
              _loggedBatchRefs.add(batchRef);
            }
          }

          _saveToCache();
        });
  }

  void _sendLocalNotification(String title, String body, bool isFinished) {
    if (isFinished) {
      // Uses your high-priority notification with sound
      NotificationService.instance.showSortingFinishedNotification(
        title: title,
        body: body,
      );
    } else {
      // Uses your low-priority notification that stays in the bar
      NotificationService.instance.showSortingStartedNotification(
        title: title,
        body: body,
      );
    }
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
