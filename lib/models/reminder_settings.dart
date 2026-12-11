/// User-controlled reminder settings. All times are minutes after midnight in
/// the device's local time zone. At most three reminders may be scheduled per
/// local calendar day.
class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.reminderTimes = const <int>[20 * 60],
    this.quietHoursEnabled = true,
    this.quietStartMinute = 22 * 60,
    this.quietEndMinute = 8 * 60,
    this.topicUpdatesEnabled = false,
  });

  static const int maximumDailyReminders = 3;

  final bool enabled;
  final List<int> reminderTimes;
  final bool quietHoursEnabled;
  final int quietStartMinute;
  final int quietEndMinute;
  final bool topicUpdatesEnabled;

  List<int> get normalizedReminderTimes {
    final unique =
        reminderTimes
            .where((minute) => minute >= 0 && minute < 24 * 60)
            .toSet()
            .toList()
          ..sort();
    return unique.take(maximumDailyReminders).toList(growable: false);
  }

  bool isWithinQuietHours(int minuteOfDay) {
    if (!quietHoursEnabled) return false;

    final minute = minuteOfDay.clamp(0, 1439).toInt();
    final start = quietStartMinute.clamp(0, 1439).toInt();
    final end = quietEndMinute.clamp(0, 1439).toInt();

    // Equal boundaries mean that quiet hours cover the entire day. This is
    // an intentional fail-closed choice rather than accidentally notifying.
    if (start == end) return true;
    if (start < end) return minute >= start && minute < end;
    return minute >= start || minute < end;
  }

  List<int> get eligibleReminderTimes {
    if (!enabled) return const <int>[];
    return normalizedReminderTimes
        .where((minute) => !isWithinQuietHours(minute))
        .toList(growable: false);
  }

  int get suppressedReminderCount => enabled
      ? normalizedReminderTimes.length - eligibleReminderTimes.length
      : 0;

  ReminderSettings copyWith({
    bool? enabled,
    List<int>? reminderTimes,
    bool? quietHoursEnabled,
    int? quietStartMinute,
    int? quietEndMinute,
    bool? topicUpdatesEnabled,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartMinute: quietStartMinute ?? this.quietStartMinute,
      quietEndMinute: quietEndMinute ?? this.quietEndMinute,
      topicUpdatesEnabled: topicUpdatesEnabled ?? this.topicUpdatesEnabled,
    );
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'enabled': enabled,
      'reminderTimes': normalizedReminderTimes,
      'quietHoursEnabled': quietHoursEnabled,
      'quietStartMinute': quietStartMinute.clamp(0, 1439).toInt(),
      'quietEndMinute': quietEndMinute.clamp(0, 1439).toInt(),
      'topicUpdatesEnabled': topicUpdatesEnabled,
    };
  }

  factory ReminderSettings.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return const ReminderSettings();

    final rawTimes = data['reminderTimes'];
    final parsedTimes = rawTimes is List
        ? rawTimes.whereType<int>().toList(growable: false)
        : const <int>[];

    return ReminderSettings(
      enabled: data['enabled'] == true,
      reminderTimes: parsedTimes.isEmpty ? const <int>[20 * 60] : parsedTimes,
      quietHoursEnabled: data['quietHoursEnabled'] != false,
      quietStartMinute: _boundedMinute(data['quietStartMinute'], 22 * 60),
      quietEndMinute: _boundedMinute(data['quietEndMinute'], 8 * 60),
      topicUpdatesEnabled: data['topicUpdatesEnabled'] == true,
    );
  }

  static int _boundedMinute(dynamic value, int fallback) {
    if (value is! int) return fallback;
    return value.clamp(0, 1439).toInt();
  }
}
