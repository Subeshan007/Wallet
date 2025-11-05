import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/document_model.dart';

/// Service handling push notifications and local notifications
class NotificationService {
  final FlutterLocalNotificationsPlugin _localNotifications;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  NotificationService(this._localNotifications);

  /// Initialize notification service
  static Future<void> initialize(FlutterLocalNotificationsPlugin plugin) async {
    // Request permission for iOS
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Initialize local notifications
    const initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initializationSettingsIOS = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

  // Initialize timezone for scheduling
  tz.initializeTimeZones();

  await plugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification tap
        _handleNotificationTap(response);
      },
    );

    // Create notification channel for Android
    const androidChannel = AndroidNotificationChannel(
      'wallet_channel',
      'Wallet Notifications',
      description: 'Notifications for document expiry and updates',
      importance: Importance.high,
    );

    final androidPlugin = plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(androidChannel);

    // On Android 13+ request notification permission at runtime
    try {
      // Some plugin versions expose requestPermission() on Android
      final dynamic dyn = androidPlugin;
      if (dyn != null) {
        await dyn.requestPermission();
      }
    } catch (_) {
      // Silently ignore if not supported
    }

    // Handle background messages
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  /// Get FCM token
  Future<String?> getFCMToken() async {
    try {
      return await _messaging.getToken();
    } catch (e) {
      print('Failed to get FCM token: $e');
      return null;
    }
  }

  /// Cancel any scheduled expiry notifications for the given document id.
  Future<void> cancelExpiryNotifications(String documentId) async {
    final base = documentId.hashCode;
    // Known IDs: base+0 (day-of), base+30 (30 days), base+7 (7 days),
    // base+100..base+199 (daily window)
    await _localNotifications.cancel(base);
    await _localNotifications.cancel(base + 30);
    await _localNotifications.cancel(base + 7);
    for (var i = 0; i < 100; i++) {
      await _localNotifications.cancel(base + 100 + i);
    }
  }

  /// Schedule multiple reminders for a document expiry at 09:00 local time:
  /// - 30 days before (if in future)
  /// - 7 days before (if in future)
  /// - Daily from 7 days before through the expiry day (inclusive)
  Future<void> scheduleExpiryNotifications(DocumentModel document, String memberName) async {
    try {
      if (document.expiresAt == null) return;

      final now = DateTime.now();
      final expires = document.expiresAt!;

      final at9 = (DateTime d) => DateTime(d.year, d.month, d.day, 9, 0);
      DateTime dayOfLocal = at9(expires);
      if (dayOfLocal.isBefore(now)) {
        // Already expired — don't schedule new ones
        return;
      }

  final androidDetails = AndroidNotificationDetails(
        'wallet_channel',
        'Wallet Notifications',
        channelDescription: 'Notifications for document expiry and updates',
        importance: Importance.high,
        priority: Priority.high,
        showWhen: true,
      );

  final iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

  final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      final base = document.id.hashCode;
      final namePrefix = memberName.isEmpty ? '' : "${memberName}'s ";
      final docName = document.displayType;

      // Helper to schedule one at a local date
      Future<void> scheduleAt(DateTime localDateTime, int id, String title, String body) async {
        final tzTime = tz.TZDateTime.from(localDateTime, tz.local);
        await _localNotifications.zonedSchedule(
          id,
          title,
          body,
          tzTime,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          payload: document.id,
          matchDateTimeComponents: DateTimeComponents.dateAndTime,
        );
      }

      // 30 days before
      final d30 = at9(expires.subtract(const Duration(days: 30)));
      if (d30.isAfter(now)) {
        await scheduleAt(
          d30,
          base + 30,
          'Document Expiring in 30 Days',
          '${namePrefix}${docName} expires in 30 days',
        );
      }

      // 7 days before
      final d7 = at9(expires.subtract(const Duration(days: 7)));
      if (d7.isAfter(now)) {
        await scheduleAt(
          d7,
          base + 7,
          'Document Expiring in 7 Days',
          '${namePrefix}${docName} expires in 7 days',
        );
      }

      // Daily from max(7 days before, tomorrow) up to expiry day inclusive
      DateTime startDaily = at9(expires.subtract(const Duration(days: 7)));
      final tomorrow9 = at9(now.add(const Duration(days: 1)));
      if (startDaily.isBefore(tomorrow9)) {
        startDaily = tomorrow9;
      }

      var cursor = startDaily;
      var idx = 0;
      while (!cursor.isAfter(dayOfLocal)) {
        await scheduleAt(
          cursor,
          base + 100 + idx,
          cursor.isAtSameMomentAs(dayOfLocal)
              ? 'Document Expiring Today'
              : 'Document Expiring Soon',
          cursor.isAtSameMomentAs(dayOfLocal)
              ? '${namePrefix}${docName} expires today'
              : '${namePrefix}${docName} is expiring soon',
        );
        idx++;
        cursor = at9(cursor.add(const Duration(days: 1)));
        if (idx > 90) break; // safety cap
      }
    } catch (e) {
      // As a fallback, show an immediate notification if within 7 days
      if (document.isExpiringSoon) {
        await _showLocalNotification(
          id: document.id.hashCode,
          title: 'Document Expiring Soon',
          body: '${document.displayType} is nearing expiry',
          payload: document.id,
        );
      }
    }
  }

  /// Show local notification
  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
  final androidDetails = AndroidNotificationDetails(
      'wallet_channel',
      'Wallet Notifications',
      channelDescription: 'Notifications for document expiry and updates',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

  final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

  final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  /// Show immediate notification
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    await _showLocalNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      payload: payload,
    );
  }

  /// Cancel notification
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id);
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
  }

  /// Handle notification tap
  static void _handleNotificationTap(NotificationResponse response) {
    // Handle navigation based on payload
    // This can be extended with navigation logic
    print('Notification tapped: ${response.payload}');
  }
}

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling background message: ${message.messageId}');
}
