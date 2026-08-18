import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../database/database_service.dart';
import '../database/models.dart';

const completeReminderActionId = 'complete_reminder';
const delayReminderActionId = 'delay_reminder';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) async {
  await _handleNotificationResponse(response);
}

@pragma('vm:entry-point')
void notificationTapForeground(NotificationResponse response) async {
  await _handleNotificationResponse(response);
}

Future<void> _handleNotificationResponse(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = DatabaseService.instance;
  await database.initialize();
  final notifications = NotificationService.instance;
  await notifications.initialize();
  await notifications.handleResponse(response, database);
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _reminderSpeechChannel =
      MethodChannel('zhiyi/reminder_speech');
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: notificationTapForeground,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notificationsAllowed =
          await android?.requestNotificationsPermission() ?? true;
      if (!notificationsAllowed) return false;
      final exactAllowed =
          await android?.canScheduleExactNotifications() ?? true;
      if (exactAllowed) return true;
      return await android?.requestExactAlarmsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  Future<bool> schedule(Reminder reminder) async {
    if (!reminder.scheduledAt.isAfter(DateTime.now())) return false;
    final id = reminder.notificationId ?? stableNotificationId(reminder.id);
    try {
      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final exactAllowed =
            await android?.canScheduleExactNotifications() ?? false;
        if (exactAllowed) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      }
      await _plugin.zonedSchedule(
        id,
        '智忆伴老提醒',
        '现在该${reminder.content}了。',
        tz.TZDateTime.from(reminder.scheduledAt.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'zhiyi_reminders',
            '生活提醒',
            channelDescription: '智忆伴老的生活事项提醒',
            importance: Importance.high,
            priority: Priority.high,
            actions: <AndroidNotificationAction>[
              AndroidNotificationAction(completeReminderActionId, '已完成'),
              AndroidNotificationAction(delayReminderActionId, '10分钟后提醒'),
            ],
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: scheduleMode,
        payload: reminder.id,
      );
      if (Platform.isAndroid) {
        try {
          await _reminderSpeechChannel.invokeMethod<bool>('schedule', {
            'id': reminder.id,
            'content': reminder.content,
            'triggerAt': reminder.scheduledAt.millisecondsSinceEpoch,
            'requestCode': id,
          });
        } catch (_) {
          // Notification delivery remains available if the native TTS bridge
          // is unavailable on a particular Android build.
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancel(Reminder reminder) async {
    final id = reminder.notificationId ?? stableNotificationId(reminder.id);
    await _plugin.cancel(id);
    if (Platform.isAndroid) {
      try {
        await _reminderSpeechChannel.invokeMethod<bool>('cancel', {
          'requestCode': id,
        });
      } catch (_) {
        // Cancellation is best effort when the native bridge is unavailable.
      }
    }
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
    if (Platform.isAndroid) {
      try {
        await _reminderSpeechChannel.invokeMethod<bool>('cancelAll');
      } catch (_) {
        // Cancellation is best effort when the native bridge is unavailable.
      }
    }
  }

  Future<void> restorePendingReminders(DatabaseService database) async {
    final reminders = await database.getPendingReminders();
    for (final reminder in reminders) {
      if (reminder.scheduledAt.isAfter(DateTime.now())) {
        await schedule(reminder);
      }
    }
    final medications = await database.listMedications();
    for (final medication in medications) {
      if (medication.isEnabled && medication.timeMinutes != null) {
        await scheduleDailyMedication(medication);
      }
    }
  }

  Future<bool> scheduleDailyMedication(MedicationRecord medication) async {
    final minutes = medication.timeMinutes;
    if (minutes == null || minutes < 0 || minutes >= 24 * 60) return false;
    final id = stableNotificationId('medication-${medication.id}');
    final now = DateTime.now();
    var next = DateTime(
      now.year,
      now.month,
      now.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    try {
      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (await android?.canScheduleExactNotifications() ?? false) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      }
      await _plugin.zonedSchedule(
        id,
        '智忆伴老用药提醒',
        '现在该按已确定的安排服用${medication.displayName}了。',
        tz.TZDateTime.from(next.toUtc(), tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'zhiyi_medications',
            '每日用药提醒',
            channelDescription: '按照已经确认的时间提供每日用药提醒',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'medication:${medication.id}',
      );
      if (Platform.isAndroid) {
        try {
          await _reminderSpeechChannel.invokeMethod<bool>('scheduleDaily', {
            'id': medication.id,
            'content': '按已确定的安排服用${medication.displayName}',
            'triggerAt': next.millisecondsSinceEpoch,
            'requestCode': id,
          });
        } catch (_) {}
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelMedication(MedicationRecord medication) async {
    final id = stableNotificationId('medication-${medication.id}');
    await _plugin.cancel(id);
    if (Platform.isAndroid) {
      try {
        await _reminderSpeechChannel.invokeMethod<bool>('cancel', {
          'requestCode': id,
        });
      } catch (_) {}
    }
  }

  Future<void> handleResponse(
    NotificationResponse response,
    DatabaseService database,
  ) async {
    final reminderId = response.payload;
    if (reminderId == null || reminderId.isEmpty) return;
    final reminder = await database.getReminder(reminderId);
    if (reminder == null || reminder.status != ReminderStatus.pending) return;

    if (response.actionId == completeReminderActionId) {
      await cancel(reminder);
      await database.updateReminder(
        reminder.copyWith(
          status: ReminderStatus.completed,
          notificationStatus: NotificationStatus.delivered,
          completedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      return;
    }

    if (response.actionId == delayReminderActionId) {
      await cancel(reminder);
      var updated = reminder.copyWith(
        scheduledAt: DateTime.now().add(const Duration(minutes: 10)),
        notificationStatus: NotificationStatus.waiting,
        updatedAt: DateTime.now(),
      );
      await database.updateReminder(updated);
      final scheduled = await schedule(updated);
      updated = updated.copyWith(
        notificationStatus: scheduled
            ? NotificationStatus.scheduled
            : NotificationStatus.failed,
        updatedAt: DateTime.now(),
      );
      await database.updateReminder(updated);
    }
  }

  int stableNotificationId(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
