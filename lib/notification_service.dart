import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:io' show Platform;

class NotificationService {
  // ---------------------------------------------------------
  // 1. SINGLETON PATTERN
  // ---------------------------------------------------------
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // ---------------------------------------------------------
  // 2. INITIALIZATION
  // ---------------------------------------------------------
  Future<void> init() async {
    // Android Settings
    // Ensure 'notification_icon' exists in android/app/src/main/res/drawable
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('notification_icon');

    // iOS Settings
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(initSettings);
  }

  // ---------------------------------------------------------
  // 3. PERMISSION REQUESTS
  // ---------------------------------------------------------
  Future<void> requestPermissions() async {
    if (Platform.isIOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    } else if (Platform.isAndroid) {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
  }

  // ---------------------------------------------------------
  // 4. NOTIFICATION TRIGGERS
  // ---------------------------------------------------------

  /// Shows a silent notification indicating the process is active
  Future<void> showSortingStartedNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'sorting_channel', // Channel ID
      'Sorting Notifications', // Channel Name
      channelDescription: 'Notifications for sorting sessions',
      importance: Importance.low, // Silent
      priority: Priority.low,
      ticker: 'Sorting Started',
      autoCancel: false, // User can't swipe it away easily while running
      ongoing: true,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(presentSound: false),
    );

    await _plugin.show(
      0, // ID 0 (We will overwrite this ID when finished)
      title,
      body,
      platformDetails,
    );
  }

  /// Shows a high-priority notification with sound when finished
  Future<void> showSortingFinishedNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'sorting_channel',
      'Sorting Notifications',
      channelDescription: 'Notifications for sorting sessions',
      importance: Importance.max, // High Importance (Heads-up display)
      priority: Priority.high,
      ticker: 'Sorting Complete',
      playSound: true,
      enableVibration: true,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _plugin.show(
      0, // Overwrites the "Started" notification
      title,
      body,
      platformDetails,
    );
  }

  /// cancel all notifications (Useful for cleanup)
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
