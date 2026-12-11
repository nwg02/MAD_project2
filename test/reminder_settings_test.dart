import 'package:flutter_test/flutter_test.dart';
import 'package:project2/models/reminder_settings.dart';

void main() {
  group('ReminderSettings quiet-hour handling', () {
    test('does not suppress a reminder outside a same-day quiet window', () {
      const settings = ReminderSettings(
        quietHoursEnabled: true,
        quietStartMinute: 12 * 60,
        quietEndMinute: 13 * 60,
      );

      expect(settings.isWithinQuietHours(11 * 60 + 59), isFalse);
      expect(settings.isWithinQuietHours(12 * 60), isTrue);
      expect(settings.isWithinQuietHours(12 * 60 + 30), isTrue);
      expect(settings.isWithinQuietHours(13 * 60), isFalse);
    });

    test('supports quiet hours that cross midnight', () {
      const settings = ReminderSettings(
        quietHoursEnabled: true,
        quietStartMinute: 22 * 60,
        quietEndMinute: 8 * 60,
      );

      expect(settings.isWithinQuietHours(21 * 60 + 59), isFalse);
      expect(settings.isWithinQuietHours(22 * 60), isTrue);
      expect(settings.isWithinQuietHours(23 * 60 + 30), isTrue);
      expect(settings.isWithinQuietHours(0), isTrue);
      expect(settings.isWithinQuietHours(7 * 60 + 59), isTrue);
      expect(settings.isWithinQuietHours(8 * 60), isFalse);
    });

    test('suppresses all times if quiet hours cover the whole day', () {
      const settings = ReminderSettings(
        enabled: true,
        reminderTimes: <int>[8 * 60, 12 * 60],
        quietHoursEnabled: true,
        quietStartMinute: 9 * 60,
        quietEndMinute: 9 * 60,
      );

      expect(settings.eligibleReminderTimes, isEmpty);
      expect(settings.suppressedReminderCount, 2);
    });

    test('disabled quiet hours never suppress reminders', () {
      const settings = ReminderSettings(
        quietHoursEnabled: false,
        quietStartMinute: 0,
        quietEndMinute: 1439,
      );

      expect(settings.isWithinQuietHours(12 * 60), isFalse);
    });
  });

  group('ReminderSettings daily cap', () {
    test('normalizes, de-duplicates, sorts, and caps at three times', () {
      const settings = ReminderSettings(
        enabled: true,
        reminderTimes: <int>[18 * 60, 8 * 60, 12 * 60, 18 * 60, 1500],
        quietHoursEnabled: false,
      );

      expect(settings.normalizedReminderTimes, <int>[8 * 60, 12 * 60, 18 * 60]);
      expect(
        settings.normalizedReminderTimes.length,
        lessThanOrEqualTo(ReminderSettings.maximumDailyReminders),
      );
      expect(settings.eligibleReminderTimes.length, 3);
    });

    test('quiet-hour reminders are removed rather than shifted later', () {
      const settings = ReminderSettings(
        enabled: true,
        reminderTimes: <int>[7 * 60, 9 * 60, 20 * 60, 22 * 60],
        quietHoursEnabled: true,
        quietStartMinute: 22 * 60,
        quietEndMinute: 8 * 60,
      );

      expect(settings.normalizedReminderTimes, <int>[7 * 60, 9 * 60, 20 * 60]);
      expect(settings.eligibleReminderTimes, <int>[9 * 60, 20 * 60]);
      expect(settings.suppressedReminderCount, 1);
    });
  });

  test('round-trips reminder preferences through Firestore-shaped data', () {
    const original = ReminderSettings(
      enabled: true,
      reminderTimes: <int>[8 * 60, 20 * 60],
      quietHoursEnabled: true,
      quietStartMinute: 22 * 60,
      quietEndMinute: 7 * 60 + 30,
      topicUpdatesEnabled: true,
    );

    final restored = ReminderSettings.fromFirestore(original.toFirestore());

    expect(restored.enabled, isTrue);
    expect(restored.reminderTimes, <int>[8 * 60, 20 * 60]);
    expect(restored.quietHoursEnabled, isTrue);
    expect(restored.quietStartMinute, 22 * 60);
    expect(restored.quietEndMinute, 7 * 60 + 30);
    expect(restored.topicUpdatesEnabled, isTrue);
  });
}
