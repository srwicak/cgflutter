import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = 
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    const AndroidInitializationSettings androidSettings = 
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    const InitializationSettings settings = 
        InitializationSettings(android: androidSettings);

    await _notifications.initialize(settings);

    // Create notification channel for background recording
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'cardioguardian_recording',
      'Recording Notifications',
      description: 'Notifications for background recording sessions',
      importance: Importance.high,
      enableVibration: false,
      playSound: false,
    );

    await _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(channel);
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool isUrgent = false, // Untuk alert penting
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'cardioguardian_recording',
      'Recording Notifications',
      channelDescription: 'Notifications for background recording sessions',
      importance: isUrgent ? Importance.max : Importance.high,
      priority: isUrgent ? Priority.max : Priority.high,
      ongoing: !isUrgent, // Alert tidak ongoing
      autoCancel: isUrgent, // Alert bisa di-dismiss
      showWhen: false,
      enableVibration: isUrgent, // Vibrate untuk alert
      playSound: isUrgent, // Sound untuk alert
    );

    final notificationDetails = 
        NotificationDetails(android: androidDetails);

    await _notifications.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  static Future<void> cancelNotification(int id) async {
    await _notifications.cancel(id);
  }

  static Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
  }
}