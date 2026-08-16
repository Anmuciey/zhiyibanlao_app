import 'package:uuid/uuid.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';

class OperationResult<T> {
  const OperationResult.success(this.value) : error = null;
  const OperationResult.failure(this.error) : value = null;

  final T? value;
  final String? error;
  bool get isSuccess => error == null;
}

class ReminderService {
  ReminderService(this.database, this.notifications);

  final DatabaseService database;
  final NotificationService notifications;
  final Uuid _uuid = const Uuid();

  Future<OperationResult<Reminder>> create({
    required String content,
    required DateTime scheduledAt,
    required String idempotencyKey,
  }) async {
    if (content.trim().isEmpty) {
      return const OperationResult.failure('提醒内容不能为空');
    }
    if (!scheduledAt.isAfter(DateTime.now())) {
      return const OperationResult.failure('提醒时间必须晚于现在');
    }

    final now = DateTime.now();
    final id = _uuid.v4();
    final notificationId = notifications.stableNotificationId(id);
    var reminder = Reminder(
      id: id,
      content: content.trim(),
      scheduledAt: scheduledAt,
      timezone: DateTime.now().timeZoneName,
      notificationId: notificationId,
      idempotencyKey: idempotencyKey,
      createdAt: now,
      updatedAt: now,
    );

    final inserted = await database.insertReminder(reminder);
    if (!inserted) return const OperationResult.failure('该操作已经执行过');

    final scheduled = await notifications.schedule(reminder);
    reminder = reminder.copyWith(
      notificationStatus:
          scheduled ? NotificationStatus.scheduled : NotificationStatus.failed,
      updatedAt: DateTime.now(),
    );
    await database.updateReminder(reminder);

    if (!scheduled) {
      return const OperationResult.failure('提醒没有成功注册到手机系统');
    }
    return OperationResult.success(reminder);
  }

  Future<void> complete(Reminder reminder) async {
    final updated = reminder.copyWith(
      status: ReminderStatus.completed,
      completedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await notifications.cancel(reminder);
    await database.updateReminder(updated);
  }

  Future<void> cancel(Reminder reminder) async {
    await notifications.cancel(reminder);
    await database.updateReminder(
      reminder.copyWith(
        status: ReminderStatus.cancelled,
        cancelledAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<OperationResult<Reminder>> delay(Reminder reminder, Duration duration) async {
    await notifications.cancel(reminder);
    var updated = reminder.copyWith(
      scheduledAt: DateTime.now().add(duration),
      notificationStatus: NotificationStatus.waiting,
      updatedAt: DateTime.now(),
    );
    await database.updateReminder(updated);
    final ok = await notifications.schedule(updated);
    updated = updated.copyWith(
      notificationStatus: ok ? NotificationStatus.scheduled : NotificationStatus.failed,
      updatedAt: DateTime.now(),
    );
    await database.updateReminder(updated);
    return ok
        ? OperationResult.success(updated)
        : const OperationResult.failure('延期后的提醒没有成功注册');
  }
}
