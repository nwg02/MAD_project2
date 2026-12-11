import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:project2/models/reminder_settings.dart';
import 'package:project2/services/notification_service.dart';
import 'package:project2/services/reminder_notification_service.dart';
import 'package:project2/services/reminder_repository.dart';

class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({required this.uid, super.key});

  final String uid;

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  final ReminderRepository _repository = ReminderRepository();
  ReminderSettings _settings = const ReminderSettings();
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _repository.load(widget.uid);
      await ReminderNotificationService.instance.applySettings(settings);
      await NotificationService.instance.setTopicSubscription(
        settings.topicUpdatesEnabled,
      );
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _loading = false;
      });
    }
  }

  void _update(ReminderSettings next) {
    setState(() => _settings = next);
  }

  Future<void> _chooseReminderTime(int index) async {
    final current = _settings.normalizedReminderTimes[index];
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'Choose a reminder time',
    );
    if (selected == null || !mounted) return;

    final updated = List<int>.of(_settings.normalizedReminderTimes);
    updated[index] = selected.hour * 60 + selected.minute;
    _update(_settings.copyWith(reminderTimes: updated));
  }

  Future<void> _addReminderTime() async {
    if (_settings.normalizedReminderTimes.length >=
        ReminderSettings.maximumDailyReminders) {
      return;
    }

    final selected = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
      helpText: 'Choose an additional reminder time',
    );
    if (selected == null || !mounted) return;

    final minute = selected.hour * 60 + selected.minute;
    final updated = List<int>.of(_settings.normalizedReminderTimes);
    if (updated.contains(minute)) {
      _showMessage('That reminder time is already selected.');
      return;
    }
    updated.add(minute);
    updated.sort();
    _update(_settings.copyWith(reminderTimes: updated));
  }

  Future<void> _chooseQuietTime({required bool start}) async {
    final current = start
        ? _settings.quietStartMinute
        : _settings.quietEndMinute;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: start ? 'Quiet hours begin' : 'Quiet hours end',
    );
    if (selected == null || !mounted) return;

    final minute = selected.hour * 60 + selected.minute;
    _update(
      start
          ? _settings.copyWith(quietStartMinute: minute)
          : _settings.copyWith(quietEndMinute: minute),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      if (_settings.enabled || _settings.topicUpdatesEnabled) {
        final permissionGranted = await NotificationService.instance
            .requestPermission();
        if (!permissionGranted) {
          _showMessage(
            'Notifications are not allowed. Enable them in Android settings to use reminders or topic updates.',
          );
          if (mounted) setState(() => _saving = false);
          return;
        }
      }

      final normalized = _settings.copyWith(
        reminderTimes: _settings.normalizedReminderTimes,
      );
      await _repository.save(widget.uid, normalized);
      await NotificationService.instance.setTopicSubscription(
        normalized.topicUpdatesEnabled,
      );
      final scheduled = await ReminderNotificationService.instance
          .applySettings(normalized);

      if (!mounted) return;
      setState(() {
        _settings = normalized;
        _saving = false;
      });

      if (!normalized.enabled) {
        _showMessage('Reminders are turned off.');
      } else if (scheduled == 0 && normalized.suppressedReminderCount > 0) {
        _showMessage(
          'Settings saved. All selected reminder times fall inside quiet hours, so they were suppressed.',
        );
      } else {
        _showMessage(
          'Settings saved. $scheduled daily reminder${scheduled == 1 ? '' : 's'} scheduled.',
        );
      }
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Could not save settings: ${error.message ?? error.code}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Could not update notifications. Please try again.');
    }
  }

  Future<void> _sendTestNotification() async {
    final granted = await NotificationService.instance.requestPermission();
    if (!granted) {
      _showMessage('Allow notifications in Android settings to run this test.');
      return;
    }
    final shown = await ReminderNotificationService.instance
        .showTestNotification();
    if (!mounted) return;
    _showMessage(
      shown
          ? 'Test notification sent. Check your notification shade.'
          : 'Could not show the test notification.',
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatMinutes(int minute) {
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    return time.format(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 36),
              const SizedBox(height: 12),
              const Text('Reminder settings could not be loaded.'),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _loadError = null;
                  });
                  _loadSettings();
                },
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final times = _settings.normalizedReminderTimes;
    final suppressed = _settings.suppressedReminderCount;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const _ReminderHeader(),
              const SizedBox(height: 28),
              Text(
                'Gentle reminders',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 7),
              const Text(
                'Choose when Mental Zen can invite you to pause and check in. You can turn reminders off at any time.',
              ),
              const SizedBox(height: 20),
              _ReminderCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Daily reminders',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Schedule up to three reminders on days you choose.',
                      ),
                      value: _settings.enabled,
                      onChanged: (value) =>
                          _update(_settings.copyWith(enabled: value)),
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Reminder times',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${_settings.enabled ? times.length : 0}/${ReminderSettings.maximumDailyReminders} per day',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var index = 0; index < times.length; index++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule_rounded),
                        title: Text(_formatMinutes(times[index])),
                        subtitle: _settings.isWithinQuietHours(times[index])
                            ? const Text(
                                'Suppressed by quiet hours',
                                style: TextStyle(color: Colors.deepOrange),
                              )
                            : null,
                        onTap: () => _chooseReminderTime(index),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Change time',
                              onPressed: () => _chooseReminderTime(index),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            if (times.length > 1)
                              IconButton(
                                tooltip: 'Remove reminder time',
                                onPressed: () {
                                  final updated = List<int>.of(times)
                                    ..removeAt(index);
                                  _update(
                                    _settings.copyWith(reminderTimes: updated),
                                  );
                                },
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                          ],
                        ),
                      ),
                    if (times.length < ReminderSettings.maximumDailyReminders)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _addReminderTime,
                          icon: const Icon(Icons.add),
                          label: const Text('Add reminder time'),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Daily cap: no more than three scheduled reminders. Each selected time can repeat once per local calendar day.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ReminderCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Quiet hours',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Do not schedule reminders during this window.',
                      ),
                      value: _settings.quietHoursEnabled,
                      onChanged: (value) =>
                          _update(_settings.copyWith(quietHoursEnabled: value)),
                    ),
                    if (_settings.quietHoursEnabled) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Quiet hours begin'),
                        trailing: TextButton(
                          onPressed: () => _chooseQuietTime(start: true),
                          child: Text(
                            _formatMinutes(_settings.quietStartMinute),
                          ),
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Quiet hours end'),
                        trailing: TextButton(
                          onPressed: () => _chooseQuietTime(start: false),
                          child: Text(_formatMinutes(_settings.quietEndMinute)),
                        ),
                      ),
                      if (suppressed > 0)
                        const Text(
                          'One or more selected reminder times are inside quiet hours. Those reminders will be suppressed rather than delivered late.',
                          style: TextStyle(
                            color: Colors.deepOrange,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ReminderCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'General app updates',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Optional announcements sent through a general Firebase topic. These are not personal mood or journal notifications.',
                      ),
                      value: _settings.topicUpdatesEnabled,
                      onChanged: (value) => _update(
                        _settings.copyWith(topicUpdatesEnabled: value),
                      ),
                    ),
                    const Text(
                      'Topic: mental_zen_general_updates. This is separate from your private daily reminder schedule.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ReminderCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Privacy and delivery',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Reminder text is generic. Mental Zen does not put journal text, mood scores, or emotion tags in notification payloads. Reminders use this device’s local time zone and inexact scheduling; Android may delay them during battery-saving periods.',
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _sendTestNotification,
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Send a test notification now'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Saving...' : 'Save reminder settings'),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _ReminderHeader extends StatelessWidget {
  const _ReminderHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: Color(0xFFE5ECE6),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.spa_rounded, color: Color(0xFF718879)),
        ),
        const SizedBox(width: 10),
        const Text(
          'MENTAL ZEN',
          style: TextStyle(
            color: Color(0xFF29352E),
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE7EAE5)),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}
