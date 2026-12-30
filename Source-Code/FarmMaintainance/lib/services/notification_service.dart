import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    final timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  int _notificationId(String taskId, int reminder) {
    final compact = taskId.replaceAll('-', '');
    final value = int.parse(compact.substring(0, 6), radix: 16);
    return value * 2 + reminder;
  }

  Future<void> cancelTask(String taskId) async {
    await _plugin.cancel(id: _notificationId(taskId, 0));
    await _plugin.cancel(id: _notificationId(taskId, 1));
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  Future<void> scheduleTask(MaintenanceTask task, Equipment equipment) async {
    await cancelTask(task.id);
    final prefs = await SharedPreferences.getInstance();
    if (task.isCompleted || !(prefs.getBool('reminders_enabled') ?? false)) {
      return;
    }

    final time = (prefs.getString('reminder_time') ?? '08:00').split(':');
    final hour = int.parse(time[0]);
    final minute = int.parse(time[1]);
    final due = task.dueDate;
    final dueAt = tz.TZDateTime(
      tz.local,
      due.year,
      due.month,
      due.day,
      hour,
      minute,
    );
    final oneDayBefore = dueAt.subtract(const Duration(days: 1));
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'maintenance_reminders',
        'Maintenance reminders',
        channelDescription: 'Reminders for scheduled equipment maintenance',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    if ((prefs.getBool('reminder_day_before') ?? true) &&
        oneDayBefore.isAfter(tz.TZDateTime.now(tz.local))) {
      await _plugin.zonedSchedule(
        id: _notificationId(task.id, 0),
        title: 'Farm Maintenance Planner',
        body: '${task.title} for ${equipment.name} is due tomorrow.',
        scheduledDate: oneDayBefore,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    if ((prefs.getBool('reminder_due_date') ?? true) &&
        dueAt.isAfter(tz.TZDateTime.now(tz.local))) {
      await _plugin.zonedSchedule(
        id: _notificationId(task.id, 1),
        title: 'Farm Maintenance Planner',
        body: '${task.title} for ${equipment.name} is due today.',
        scheduledDate: dueAt,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> scheduleDailyOverdueReminder() async {
    const id = 1900000000;
    await _plugin.cancel(id: id);
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('reminders_enabled') ?? false) ||
        !(prefs.getBool('daily_overdue_reminder') ?? false)) {
      return;
    }
    final time = (prefs.getString('reminder_time') ?? '08:00').split(':');
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      int.parse(time[0]),
      int.parse(time[1]),
    );
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: id,
      title: 'Farm Maintenance Planner',
      body: 'Review your overdue equipment maintenance tasks.',
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'overdue_reminders',
          'Overdue maintenance reminders',
          channelDescription: 'Daily reminders to review overdue maintenance',
          importance: Importance.defaultImportance,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
