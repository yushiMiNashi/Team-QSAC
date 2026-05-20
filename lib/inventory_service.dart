import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';

class InventoryService extends ChangeNotifier {
  static final InventoryService instance = InventoryService._internal();
  factory InventoryService() => instance;
  InventoryService._internal();

  final _supabase = Supabase.instance.client;

  double _availableGoodWeightKg = 0.0;
  double _availableLowWeightKg = 0.0;

  String? _goodHistoryValue;
  String? _goodHistoryDesc;
  String? _lowHistoryValue;
  String? _lowHistoryDesc;

  // Getters for UI
  double get availableGoodWeightKg => _availableGoodWeightKg;
  double get availableLowWeightKg => _availableLowWeightKg;

  String? get goodHistoryValue => _goodHistoryValue;
  String? get goodHistoryDesc => _goodHistoryDesc;
  String? get lowHistoryValue => _lowHistoryValue;
  String? get lowHistoryDesc => _lowHistoryDesc;

  /// Fetches real-time available stock and updates history strings
  Future<void> refreshInventory() async {
    try {
      // 1. Calculate current available weights (Sum of all changes)
      final List<dynamic> logs = await _supabase
          .from('bean_inventory_logs')
          .select('grade, weight_change');

      // AFTER (correct - dividing by 1000 to convert g → kg)
      double goodSum = 0.0;
      double lowSum = 0.0;

      for (var log in logs) {
        final weight = (log['weight_change'] as num).toDouble();
        if (log['grade'] == 'good') {
          goodSum += weight;
        } else {
          lowSum += weight;
        }
      }

      _availableGoodWeightKg = goodSum;
      _availableLowWeightKg = lowSum;

      // 2. Fetch latest history tags for 'good' grade
      // 2. Fetch latest history tags for 'good' grade
      final lastGood = await _supabase
          .from('bean_inventory_logs')
          .select()
          .eq('grade', 'good')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (lastGood != null) {
        final weight = (lastGood['weight_change'] as num).toDouble();
        _goodHistoryValue = _formatWeightHistory(weight);
        // ✅ UPDATED: Pass weight parameter here
        _goodHistoryDesc = _formatTimeDescription(
            lastGood['created_at'], lastGood['action_type'], weight);
      }

      // 3. Fetch latest history tags for 'low' grade
      final lastLow = await _supabase
          .from('bean_inventory_logs')
          .select()
          .eq('grade', 'low')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (lastLow != null) {
        final weight = (lastLow['weight_change'] as num).toDouble();
        _lowHistoryValue = _formatWeightHistory(weight);
        // ✅ UPDATED: Pass weight parameter here
        _lowHistoryDesc = _formatTimeDescription(
            lastLow['created_at'], lastLow['action_type'], weight);
      }

      notifyListeners();
    } catch (e) {
      print("Error refreshing inventory logs: $e");
    }
  }

  /// Adds a new inventory transaction log to Supabase
  Future<void> addInventoryLog({
    required String grade,
    required double weightChange,
    required String actionType,
    String? referenceId,
  }) async {
    try {

      print(
          "🚀 ATTEMPTING DB INSERT: grade=$grade, weight=$weightChange, ref=$referenceId");
      final response = await _supabase.from('bean_inventory_logs').insert({
        'grade': grade,
        'weight_change': weightChange,
        'action_type': actionType,
        'reference_id': referenceId,
      }).select();

      print("✅ DB INSERT SUCCESS: ${response}");

      // Refresh calculations right away
      await refreshInventory();
    } catch (e) {

      print("❌ DATABASE CRASHED ON INSERT LOG: $e");
      print("Error logging inventory item: $e");
      rethrow;
    }
  }

  // --- Utility Formatting Helpers ---

  String _formatWeightHistory(double weight) {
    // If weight is less than 1kg, format as grams, else format as kg
    final isPositive = weight >= 0;
    final absoluteVal = weight.abs();

    String valueStr;
    if (absoluteVal < 1.0) {
      valueStr = "${(absoluteVal * 1000).toStringAsFixed(0)}g";
    } else {
      valueStr = "${absoluteVal.toStringAsFixed(1)}kg";
    }

    return isPositive ? "+$valueStr " : "-$valueStr ";
  }

  String _formatTimeDescription(
      String timestampStr, String actionType, double weight) {
    final DateTime dateTime = DateTime.parse(timestampStr).toLocal();
    final DateTime now = DateTime.now();
    final Duration difference = now.difference(dateTime);

    String timePhrase = "recently".tr();

    if (difference.inMinutes < 60) {
      timePhrase = "just_now".tr();
    } else if (difference.inHours < 24) {
      timePhrase = "today".tr();
    } else if (difference.inDays == 1) {
      timePhrase = "yesterday".tr();
    } else if (difference.inDays < 7) {
      timePhrase = "days_ago".tr(args: [difference.inDays.toString()]);
    } else {
      timePhrase = DateFormat('MMM d').format(dateTime);
    }

    // ================================================================
    // ✅ SMART VERB LOGIC: Checks both string action AND math value
    // ================================================================
    String verb = 'sold'.tr();

    if (actionType == 'sorting_addition') {
      verb = weight < 0 ? 'cancelled'.tr() : 'added'.tr();
    }

    return "$verb $timePhrase";
  }
}
