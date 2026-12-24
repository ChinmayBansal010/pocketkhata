import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../models/personal_reminder.dart';
import '../models/government_holiday.dart';
import 'native_alarm_service.dart';

class ReminderNotificationService {
  ReminderNotificationService._();

  static final ReminderNotificationService instance =
      ReminderNotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _exactAlarmPermissionRequested = false;

  bool get _notificationsSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get _nativeAlarmSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (_initialized || !_notificationsSupported) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    try {
      final initialized = await _plugin.initialize(settings);
      debugPrint('[ReminderNotifications] Plugin initialized: $initialized');
      final android =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final notificationPermission =
          await android?.requestNotificationsPermission();
      debugPrint(
        '[ReminderNotifications] Android notification permission: $notificationPermission',
      );
      final exactAlarmPermission =
          await android?.canScheduleExactNotifications();
      debugPrint(
        '[ReminderNotifications] Exact alarm permission: $exactAlarmPermission',
      );
      final ios =
          _plugin.resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      final iosPermission = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint(
        '[ReminderNotifications] iOS notification permission: $iosPermission',
      );
      _initialized = true;
    } catch (error, stackTrace) {
      debugPrint('[ReminderNotifications] Initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  int _notificationId(String id, int alertIndex) {
    final base = id.codeUnits.fold<int>(
      17,
      (value, unit) => (value * 31 + unit) & 0x3fffffff,
    );
    return (base + alertIndex) & 0x7fffffff;
  }

  DateTime _nextOccurrence(PersonalReminder reminder, DateTime now) {
    final source = reminder.eventDate;
    if (!reminder.isYearly) {
      return DateTime(
        source.year,
        source.month,
        source.day,
        reminder.hour,
        reminder.minute,
      );
    }
    var year = now.year;
    var candidate = DateTime(
      year,
      source.month,
      source.day,
      reminder.hour,
      reminder.minute,
    );
    if (candidate.isBefore(now)) {
      year++;
      candidate = DateTime(
        year,
        source.month,
        source.day,
        reminder.hour,
        reminder.minute,
      );
    }
    return candidate;
  }

  Future<AndroidScheduleMode> _androidScheduleMode(
    AndroidFlutterLocalNotificationsPlugin? android,
  ) async {
    if (defaultTargetPlatform != TargetPlatform.android || android == null) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    final canSchedule = await android.canScheduleExactNotifications() ?? false;
    debugPrint(
      '[ReminderNotifications] Exact alarm permission before scheduling: $canSchedule',
    );
    if (canSchedule) return AndroidScheduleMode.exactAllowWhileIdle;
    if (_exactAlarmPermissionRequested) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    _exactAlarmPermissionRequested = true;
    final granted = await android.requestExactAlarmsPermission() ?? false;
    debugPrint(
      '[ReminderNotifications] Exact alarm permission request result: $granted',
    );
    return granted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> schedule(PersonalReminder reminder) async {
    if (!_notificationsSupported) return;
    try {
      await initialize();
      await cancel(reminder.id);
      if (reminder.completed) return;

      final now = DateTime.now();
      final days = [...reminder.alertDays]..sort((a, b) => b.compareTo(a));
      final firstEvent = _nextOccurrence(reminder, now);
      final occurrences = reminder.isYearly
          ? List.generate(
              5,
              (index) => DateTime(
                firstEvent.year + index,
                reminder.eventDate.month,
                reminder.eventDate.day,
                reminder.hour,
                reminder.minute,
              ),
            )
          : [firstEvent];

      var scheduledCount = 0;
      for (var yearIndex = 0; yearIndex < occurrences.length; yearIndex++) {
        final event = occurrences[yearIndex];
        for (var alertIndex = 0; alertIndex < days.length; alertIndex++) {
          final alertDate = event.subtract(Duration(days: days[alertIndex]));
          if (!alertDate.isAfter(now)) continue;
          final id = _notificationId(reminder.id, yearIndex * 12 + alertIndex);
          final body = reminder.description.isEmpty
              ? _labelFor(reminder, days[alertIndex])
              : reminder.description;
          if (_nativeAlarmSupported) {
            await NativeAlarmService.schedule(
              id: id,
              title: reminder.title,
              body: body,
              scheduledAt: alertDate,
            );
          } else {
            await _plugin.zonedSchedule(
              id,
              reminder.title,
              body,
              tz.TZDateTime.from(alertDate, tz.local),
              const NotificationDetails(iOS: DarwinNotificationDetails()),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: reminder.id,
            );
          }
          scheduledCount++;
        }
      }
      debugPrint(
        '[ReminderNotifications] Alarm scheduling complete. New alarms: $scheduledCount.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ReminderNotifications] Failed to schedule reminder ${reminder.id}: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<void> scheduleGovernmentHoliday(GovernmentHoliday holiday) async {
    if (!_notificationsSupported) return;
    await initialize();
    final notificationKey = 'government-holiday-${holiday.id}';
    await cancel(notificationKey);
    if (holiday.isCancelled) return;

    final eventDate = DateTime(
      holiday.date.year,
      holiday.date.month,
      holiday.date.day,
      9,
    );
    final alertDate = eventDate.subtract(const Duration(days: 1));
    if (!alertDate.isAfter(DateTime.now())) return;

    await _plugin.zonedSchedule(
      _notificationId(notificationKey, 0),
      'Tomorrow: ${holiday.title}',
      '${holiday.category} holiday in Delhi',
      tz.TZDateTime.from(alertDate, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'government_holidays',
          'Government holiday alerts',
          channelDescription: 'Alerts before Delhi Government holidays',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: holiday.id,
    );
  }

  String _labelFor(PersonalReminder reminder, int days) {
    if (days == 0) return '${reminder.type} reminder today';
    return '${reminder.type} in $days day${days == 1 ? '' : 's'}';
  }

  Future<void> cancel(String id) async {
    if (!_notificationsSupported) return;
    await initialize();
    for (var index = 0; index < 60; index++) {
      final notificationId = _notificationId(id, index);
      if (_nativeAlarmSupported) {
        await NativeAlarmService.cancel(notificationId);
      } else {
        await _plugin.cancel(notificationId);
      }
    }
  }

  Future<void> rescheduleAll(List<PersonalReminder> reminders) async {
    if (!_notificationsSupported) return;
    await initialize();
    for (final reminder in reminders) {
      await schedule(reminder);
    }
  }
}
