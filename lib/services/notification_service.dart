import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:project2/firebase_options.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

const String mentalZenUpdatesTopic = 'mental_zen_general_updates';

@pragma('vm:entry-point')
Future<void> mentalZenFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'mental_zen_reminders',
    'Mental Zen reminders',
    description: 'User-scheduled Mental Zen check-in reminders.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _navigationController =
      StreamController<String>.broadcast();

  Stream<String> get navigationStream => _navigationController.stream;

  bool _initialized = false;
  String? _initialRoute;

  Future<void> initialize() async {
    if (_initialized) return;

    timezone_data.initializeTimeZones();
    try {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));
    } catch (error) {
      // Keep the app usable even if a device does not expose its IANA zone.
      // The UI documents that schedules use the device's local time.
      debugPrint('Mental Zen: local time-zone lookup failed: $error');
    }

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        _publishRoute(response.payload);
      },
    );

    final androidNotifications = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidNotifications?.createNotificationChannel(_channel);

    FirebaseMessaging.onBackgroundMessage(
      mentalZenFirebaseMessagingBackgroundHandler,
    );
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageOpened);

    final localLaunchDetails = await _localNotifications
        .getNotificationAppLaunchDetails();
    if (localLaunchDetails?.didNotificationLaunchApp == true) {
      _initialRoute = _normalizeRoute(
        localLaunchDetails?.notificationResponse?.payload,
      );
    }

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _initialRoute = _normalizeRoute(initialMessage.data['route']);
    }

    _initialized = true;
  }

  String? takeInitialRoute() {
    final route = _initialRoute;
    _initialRoute = null;
    return route;
  }

  Future<bool> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<void> setTopicSubscription(bool enabled) async {
    if (enabled) {
      await FirebaseMessaging.instance.subscribeToTopic(mentalZenUpdatesTopic);
    } else {
      await FirebaseMessaging.instance.unsubscribeFromTopic(
        mentalZenUpdatesTopic,
      );
    }
  }

  Future<void> showScheduledReminderTest() async {
    await _localNotifications.show(
      1099,
      'A moment for yourself',
      'Your Mental Zen reminder is working. Take a moment to check in.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'mental_zen_reminders',
          'Mental Zen reminders',
          channelDescription: 'User-scheduled Mental Zen check-in reminders.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: 'reminders',
    );
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      message.hashCode,
      notification.title ?? 'Mental Zen',
      notification.body ?? 'You have an update.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'mental_zen_reminders',
          'Mental Zen reminders',
          channelDescription: 'Mental Zen reminders and app updates.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: _normalizeRoute(message.data['route']),
    );
  }

  void _handleRemoteMessageOpened(RemoteMessage message) {
    _publishRoute(message.data['route']);
  }

  void _publishRoute(String? route) {
    if (_navigationController.isClosed) return;
    final normalizedRoute = _normalizeRoute(route);
    if (!_navigationController.hasListener) {
      _initialRoute = normalizedRoute;
      return;
    }
    _navigationController.add(normalizedRoute);
  }

  String _normalizeRoute(Object? value) {
    const allowed = <String>{
      'home',
      'journal',
      'insights',
      'resources',
      'reminders',
    };
    final route = value is String ? value : 'home';
    return allowed.contains(route) ? route : 'home';
  }
}
