import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:project2/models/reminder_settings.dart';
import 'package:project2/services/notification_service.dart';
import 'package:timezone/timezone.dart' as timezone;

class ReminderNotificationService {
  ReminderNotificationService._();

  static final ReminderNotificationService instance =
      ReminderNotificationService._();

  static const int _firstNotificationId = 1000;
  static const int _maximumScheduledPerDay =
      ReminderSettings.maximumDailyReminders;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Replaces all prior reminder alarms with the user's latest settings.
  /// Returns how many daily reminders were scheduled; quiet-hour reminders
  /// are intentionally suppressed and never queued for later delivery.
  Future<int> applySettings(ReminderSettings settings) async {
    await cancelAll();
    if (!settings.enabled) return 0;

    final eligibleTimes = settings.eligibleReminderTimes
        .take(_maximumScheduledPerDay)
        .toList(growable: false);

    for (var index = 0; index < eligibleTimes.length; index++) {
      final minute = eligibleTimes[index];
      final hour = minute ~/ 60;
      final minuteOfHour = minute % 60;
      final now = timezone.TZDateTime.now(timezone.local);
      var firstOccurrence = timezone.TZDateTime(
        timezone.local,
        now.year,
        now.month,
        now.day,
        hour,
        minuteOfHour,
      );
      if (!firstOccurrence.isAfter(now)) {
        firstOccurrence = timezone.TZDateTime(
          timezone.local,
          now.year,
          now.month,
          now.day + 1,
          hour,
          minuteOfHour,
        );
      }

      await _plugin.zonedSchedule(
        _firstNotificationId + index,
        'A moment for yourself',
        'Take a moment to check in with how you are feeling.',
        firstOccurrence,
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
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'reminders',
      );
    }

    return eligibleTimes.length;
  }

  Future<void> cancelAll() async {
    for (var index = 0; index < _maximumScheduledPerDay; index++) {
      await _plugin.cancel(_firstNotificationId + index);
    }
  }

  Future<bool> showTestNotification() async {
    try {
      await NotificationService.instance.showScheduledReminderTest();
      return true;
    } catch (_) {
      return false;
    }
  }
}
