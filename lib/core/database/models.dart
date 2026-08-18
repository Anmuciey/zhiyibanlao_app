enum ReminderStatus { pending, completed, cancelled }

enum NotificationStatus { waiting, scheduled, failed, delivered }

class Reminder {
  Reminder({
    required this.id,
    required this.content,
    required this.scheduledAt,
    required this.timezone,
    this.status = ReminderStatus.pending,
    this.notificationStatus = NotificationStatus.waiting,
    this.notificationId,
    required this.idempotencyKey,
    required this.createdAt,
    required this.updatedAt,
    this.completedAt,
    this.cancelledAt,
  });

  final String id;
  final String content;
  final DateTime scheduledAt;
  final String timezone;
  final ReminderStatus status;
  final NotificationStatus notificationStatus;
  final int? notificationId;
  final String idempotencyKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;

  Reminder copyWith({
    String? content,
    DateTime? scheduledAt,
    ReminderStatus? status,
    NotificationStatus? notificationStatus,
    int? notificationId,
    DateTime? updatedAt,
    DateTime? completedAt,
    DateTime? cancelledAt,
  }) {
    return Reminder(
      id: id,
      content: content ?? this.content,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      timezone: timezone,
      status: status ?? this.status,
      notificationStatus: notificationStatus ?? this.notificationStatus,
      notificationId: notificationId ?? this.notificationId,
      idempotencyKey: idempotencyKey,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'content': content,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'timezone': timezone,
        'status': status.name,
        'notification_status': notificationStatus.name,
        'notification_id': notificationId,
        'idempotency_key': idempotencyKey,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'completed_at': completedAt?.toUtc().toIso8601String(),
        'cancelled_at': cancelledAt?.toUtc().toIso8601String(),
      };

  factory Reminder.fromMap(Map<String, Object?> map) => Reminder(
        id: map['id']! as String,
        content: map['content']! as String,
        scheduledAt: DateTime.parse(map['scheduled_at']! as String).toLocal(),
        timezone: map['timezone']! as String,
        status: ReminderStatus.values.byName(map['status']! as String),
        notificationStatus: NotificationStatus.values
            .byName(map['notification_status']! as String),
        notificationId: map['notification_id'] as int?,
        idempotencyKey: map['idempotency_key']! as String,
        createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at']! as String).toLocal(),
        completedAt: map['completed_at'] == null
            ? null
            : DateTime.parse(map['completed_at']! as String).toLocal(),
        cancelledAt: map['cancelled_at'] == null
            ? null
            : DateTime.parse(map['cancelled_at']! as String).toLocal(),
      );
}

class ObjectMemory {
  ObjectMemory({
    required this.id,
    required this.objectName,
    required this.locationText,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String objectName;
  final String locationText;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'object_name': objectName,
        'location_text': locationText,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory ObjectMemory.fromMap(Map<String, Object?> map) => ObjectMemory(
        id: map['id']! as String,
        objectName: map['object_name']! as String,
        locationText: map['location_text']! as String,
        createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at']! as String).toLocal(),
      );
}

class MedicationRecord {
  MedicationRecord({
    required this.id,
    required this.displayName,
    required this.scheduleText,
    this.timeMinutes,
    this.isEnabled = true,
    this.locationText,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String displayName;
  final String scheduleText;

  /// Minutes after midnight for a confirmed daily schedule. Legacy records
  /// keep this null so the app never guesses a medication time.
  final int? timeMinutes;
  final bool isEnabled;
  final String? locationText;
  final DateTime createdAt;
  final DateTime updatedAt;

  MedicationRecord copyWith({
    String? displayName,
    String? scheduleText,
    int? timeMinutes,
    bool? isEnabled,
    String? locationText,
    DateTime? updatedAt,
  }) =>
      MedicationRecord(
        id: id,
        displayName: displayName ?? this.displayName,
        scheduleText: scheduleText ?? this.scheduleText,
        timeMinutes: timeMinutes ?? this.timeMinutes,
        isEnabled: isEnabled ?? this.isEnabled,
        locationText: locationText ?? this.locationText,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'display_name': displayName,
        'schedule_text': scheduleText,
        'time_minutes': timeMinutes,
        'is_enabled': isEnabled ? 1 : 0,
        'location_text': locationText,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory MedicationRecord.fromMap(Map<String, Object?> map) =>
      MedicationRecord(
        id: map['id']! as String,
        displayName: map['display_name']! as String,
        scheduleText: map['schedule_text']! as String,
        timeMinutes: map['time_minutes'] as int?,
        isEnabled: (map['is_enabled'] as int? ?? 1) == 1,
        locationText: map['location_text'] as String?,
        createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
        updatedAt: DateTime.parse(map['updated_at']! as String).toLocal(),
      );
}
