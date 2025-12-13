import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';

// ======================================================
// 1. DATA MODEL CLASS
// ======================================================

class SortingSession {
  final String id;
  final DateTime timestamp;

  // Target values (The final goal of the simulation)
  final int targetGoodCount;
  final int targetLowCount;
  final double targetGoodWeight;
  final double targetLowWeight;

  // The market price at the moment sorting started (Locked-in Price)
  final double marketPriceAtTimeOfSorting;

  // Current values (Updates live during simulation)
  int currentGoodCount;
  int currentLowCount;
  double currentGoodWeight;
  double currentLowWeight;
  bool isInProcess;

  SortingSession({
    required this.id,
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

  /// Converts object to JSON Map
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'targetGoodCount': targetGoodCount,
      'targetLowCount': targetLowCount,
      'targetGoodWeight': targetGoodWeight,
      'targetLowWeight': targetLowWeight,
      'marketPriceAtTimeOfSorting': marketPriceAtTimeOfSorting,
    };
  }

  /// Creates object from JSON Map
  factory SortingSession.fromJson(Map<String, dynamic> json) {
    final int targetGood = json['targetGoodCount'];
    final int targetLow = json['targetLowCount'];
    final double targetGoodWeight = json['targetGoodWeight'];
    final double targetLowWeight = json['targetLowWeight'];

    return SortingSession(
      id: json['id'],
      timestamp: DateTime.parse(json['timestamp']),
      targetGoodCount: targetGood,
      targetLowCount: targetLow,
      targetGoodWeight: targetGoodWeight,
      targetLowWeight: targetLowWeight,
      // Default to 0.0 for legacy data compatibility
      marketPriceAtTimeOfSorting:
          json['marketPriceAtTimeOfSorting']?.toDouble() ?? 0.0,
      isInProcess: false, // Loaded sessions are always finished
      currentGoodCount: targetGood,
      currentLowCount: targetLow,
      currentGoodWeight: targetGoodWeight,
      currentLowWeight: targetLowWeight,
    );
  }
}

// ======================================================
// 2. SERVICE CLASS (Singleton Provider)
// ======================================================

class SortingService with ChangeNotifier {
  SortingService._();
  static final SortingService instance = SortingService._();

  final List<SortingSession> sessions = [];
  final Random _random = Random();
  static const String _kSessionsKey = 'sorting_sessions';

  // --- Initialization ---

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final String? sessionsString = prefs.getString(_kSessionsKey);

    if (sessionsString != null) {
      try {
        final List<dynamic> sessionList = jsonDecode(sessionsString);
        sessions.clear();
        sessions.addAll(
            sessionList.map((json) => SortingSession.fromJson(json)).toList());
      } catch (e) {
        debugPrint('Error loading sessions: $e');
        await prefs.remove(_kSessionsKey); // Clear corrupted data
      }
    }
    notifyListeners();
  }

  Future<void> _saveSessions() async {
    final prefs = await SharedPreferences.getInstance();
    // Only save finished sessions to avoid saving mid-process state as final
    final List<SortingSession> finishedSessions =
        sessions.where((s) => !s.isInProcess).toList();

    final String sessionsString =
        jsonEncode(finishedSessions.map((s) => s.toJson()).toList());

    await prefs.setString(_kSessionsKey, sessionsString);
  }

  // --- Logic: Simulation ---

  /// Starts a simulated sorting session with live updates
  void startSortingSimulation({
    required String notifStartedTitle,
    required String notifStartedBody,
    required String notifCompleteTitle,
    required String notifCompleteBody,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Check Notifications Setting
    final bool notificationsOn =
        prefs.getBool('notifications_enabled') ?? false;

    if (notificationsOn) {
      NotificationService.instance.showSortingStartedNotification(
        title: notifStartedTitle,
        body: notifStartedBody,
      );
    }

    // 2. Get Current Market Price (Locked-in for this session)
    final String priceString = prefs.getString('market_price') ?? "0";
    final double marketPrice = double.tryParse(priceString) ?? 0.0;

    // 3. Generate Random Target Data
    final int totalBeanCount = _random.nextInt(11) + 20; // 20 to 30 beans
    final int targetGoodCount = _random.nextInt(totalBeanCount - 1) + 1;
    final int targetLowCount = totalBeanCount - targetGoodCount;

    // Constants for weight calculation
    const double goodBeanWeight = 1.685;
    const double lowBeanWeight = 1.2;

    final double targetGoodWeight = targetGoodCount * goodBeanWeight;
    final double targetLowWeight = targetLowCount * lowBeanWeight;
    final String sessionId = DateTime.now().millisecondsSinceEpoch.toString();

    // 4. Create New Session
    final newSession = SortingSession(
      id: sessionId,
      timestamp: DateTime.now(),
      targetGoodCount: targetGoodCount,
      targetLowCount: targetLowCount,
      targetGoodWeight: targetGoodWeight,
      targetLowWeight: targetLowWeight,
      marketPriceAtTimeOfSorting: marketPrice,
      isInProcess: true,
    );

    sessions.insert(0, newSession);
    notifyListeners();

    // 5. Prepare Simulation Sequence
    List<bool> beansToSort = [];
    beansToSort.addAll(List.generate(targetGoodCount, (_) => true)); // Good
    beansToSort.addAll(List.generate(targetLowCount, (_) => false)); // Bad
    beansToSort.shuffle(_random); // Randomize order

    int beanIndex = 0;

    // 6. Start Timer Loop
    Timer.periodic(const Duration(milliseconds: 800), (timer) async {
      // Find session index again (safe check)
      final sessionIndex = sessions.indexWhere((s) => s.id == sessionId);
      if (sessionIndex == -1) {
        timer.cancel();
        return;
      }
      final session = sessions[sessionIndex];

      // Check if finished
      if (beanIndex >= beansToSort.length) {
        timer.cancel();

        // Finalize values
        session.currentGoodCount = session.targetGoodCount;
        session.currentLowCount = session.targetLowCount;
        session.currentGoodWeight = session.targetGoodWeight;
        session.currentLowWeight = session.targetLowWeight;
        session.isInProcess = false;

        await _saveSessions();

        // Send Completion Notification
        if (notificationsOn) {
          NotificationService.instance.showSortingFinishedNotification(
            title: notifCompleteTitle,
            body: notifCompleteBody,
          );
        }
        notifyListeners();
        return;
      }

      // Process next bean
      bool isGoodBean = beansToSort[beanIndex];
      if (isGoodBean) {
        session.currentGoodCount++;
        session.currentGoodWeight += goodBeanWeight;
      } else {
        session.currentLowCount++;
        session.currentLowWeight += lowBeanWeight;
      }

      notifyListeners();
      beanIndex++;
    });
  }

  // --- Logic: Delete ---

  void deleteSession(String sessionId) async {
    sessions.removeWhere((session) => session.id == sessionId);
    await _saveSessions();
    notifyListeners();
  }
}
