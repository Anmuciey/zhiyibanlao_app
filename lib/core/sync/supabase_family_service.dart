import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../database/database_service.dart';
import '../database/models.dart';
import '../notification/notification_service.dart';

class FamilyPairing {
  const FamilyPairing({required this.elderId, required this.code});

  final String elderId;
  final String code;
}

class FamilySnapshot {
  const FamilySnapshot({
    required this.elderName,
    required this.reminders,
    required this.memories,
    required this.medications,
  });

  final String elderName;
  final List<FamilyReminder> reminders;
  final List<FamilyMemory> memories;
  final List<FamilyMedication> medications;

  factory FamilySnapshot.fromJson(Map<String, dynamic> json) {
    final elder = (json['elder'] as Map?)?.cast<String, dynamic>() ?? {};
    final reminders = (json['reminders'] as List? ?? [])
        .whereType<Map>()
        .map((item) => FamilyReminder.fromJson(item.cast<String, dynamic>()))
        .toList();
    final memories = (json['memories'] as List? ?? [])
        .whereType<Map>()
        .map((item) => FamilyMemory.fromJson(item.cast<String, dynamic>()))
        .toList();
    final medications = (json['medications'] as List? ?? [])
        .whereType<Map>()
        .map((item) => FamilyMedication.fromJson(item.cast<String, dynamic>()))
        .toList();
    return FamilySnapshot(
      elderName: elder['display_name'] as String? ?? '老人',
      reminders: reminders,
      memories: memories,
      medications: medications,
    );
  }
}

class FamilyMedication {
  const FamilyMedication({
    required this.id,
    required this.displayName,
    required this.timeMinutes,
    required this.isEnabled,
    required this.updatedAt,
  });

  final String id;
  final String displayName;
  final int timeMinutes;
  final bool isEnabled;
  final DateTime updatedAt;

  factory FamilyMedication.fromJson(Map<String, dynamic> json) =>
      FamilyMedication(
        id: json['id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? '',
        timeMinutes: (json['time_minutes'] as num?)?.toInt() ?? 0,
        isEnabled: json['is_enabled'] as bool? ?? true,
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class FamilyReminder {
  const FamilyReminder({
    required this.id,
    required this.content,
    required this.scheduledAt,
    required this.status,
    required this.updatedAt,
  });

  final String id;
  final String content;
  final DateTime scheduledAt;
  final String status;
  final DateTime updatedAt;

  factory FamilyReminder.fromJson(Map<String, dynamic> json) => FamilyReminder(
        id: json['id'] as String? ?? '',
        content: json['content'] as String? ?? '',
        scheduledAt: DateTime.tryParse(json['scheduled_at'] as String? ?? '') ??
            DateTime.now(),
        status: json['status'] as String? ?? 'pending',
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class FamilyMemory {
  const FamilyMemory({
    required this.id,
    required this.objectName,
    required this.locationText,
    required this.updatedAt,
  });

  final String id;
  final String objectName;
  final String locationText;
  final DateTime updatedAt;

  factory FamilyMemory.fromJson(Map<String, dynamic> json) => FamilyMemory(
        id: json['id'] as String? ?? '',
        objectName: json['object_name'] as String? ?? '',
        locationText: json['location_text'] as String? ?? '',
        updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

class SupabaseFamilyService {
  SupabaseFamilyService._();

  static final SupabaseFamilyService instance = SupabaseFamilyService._();

  // Publishable keys are intended for client applications. RLS and the RPC
  // functions in SUPABASE_FAMILY_READONLY_SETUP.sql enforce data access.
  static const _defaultUrl = 'https://slxljespmjjnyttnrzli.supabase.co';
  static const _defaultPublishableKey =
      'sb_publishable_wxnxgAbvOUDMilr6CnGIfw_tbsGbGx1';

  String get _url => const String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: _defaultUrl,
      ).replaceFirst(RegExp(r'\/$'), '');

  String get _key => const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
        defaultValue: _defaultPublishableKey,
      );

  Future<FamilyPairing> createElderAccount(String displayName) async {
    final data = await _rpc('create_elder_account', {
      'p_display_name': displayName,
    });
    final row = data is List && data.isNotEmpty ? data.first : data;
    if (row is! Map) throw const FamilySyncException('邀请码生成失败');
    final map = row.cast<String, dynamic>();
    final elderId = map['elder_id'] as String?;
    final code = map['pairing_code'] as String?;
    if (elderId == null || code == null) {
      throw const FamilySyncException('邀请码生成结果无效');
    }
    return FamilyPairing(elderId: elderId, code: code);
  }

  Future<void> syncReminder(String code, Reminder reminder) async {
    await _rpc('sync_reminder', {
      'p_pairing_code': code,
      'p_id': reminder.id,
      'p_content': reminder.content,
      'p_scheduled_at': reminder.scheduledAt.toUtc().toIso8601String(),
      'p_status': reminder.status.name,
    });
  }

  Future<void> syncMemory(String code, ObjectMemory memory,
      {required bool shared}) async {
    await _rpc('sync_memory', {
      'p_pairing_code': code,
      'p_id': memory.id,
      'p_object_name': memory.objectName,
      'p_location_text': memory.locationText,
      'p_is_shared': shared,
    });
  }

  Future<void> syncMedication(String code, MedicationRecord medication) async {
    final minutes = medication.timeMinutes;
    if (minutes == null) return;
    await _rpc('sync_medication', {
      'p_pairing_code': code,
      'p_id': medication.id,
      'p_display_name': medication.displayName,
      'p_time_minutes': minutes,
      'p_is_enabled': medication.isEnabled,
      'p_updated_at': medication.updatedAt.toUtc().toIso8601String(),
    });
  }

  Future<void> saveRemoteMedication({
    required String code,
    String? id,
    required String displayName,
    required int timeMinutes,
    required bool isEnabled,
  }) async {
    if (displayName.trim().isEmpty || timeMinutes < 0 || timeMinutes >= 1440) {
      throw const FamilySyncException('药品名称或提醒时间无效');
    }
    await _rpc('family_save_medication', {
      'p_pairing_code': code,
      'p_id': id ?? const Uuid().v4(),
      'p_display_name': displayName.trim(),
      'p_time_minutes': timeMinutes,
      'p_is_enabled': isEnabled,
    });
  }

  Future<void> addRemoteReminder({
    required String code,
    required String content,
    required DateTime scheduledAt,
  }) async {
    if (content.trim().isEmpty) {
      throw const FamilySyncException('提醒内容不能为空');
    }
    if (!scheduledAt.isAfter(DateTime.now())) {
      throw const FamilySyncException('提醒时间必须晚于现在');
    }
    await _rpc('family_add_reminder', {
      'p_pairing_code': code,
      'p_id': const Uuid().v4(),
      'p_content': content.trim(),
      'p_scheduled_at': scheduledAt.toUtc().toIso8601String(),
    });
  }

  Future<void> addRemoteMemory({
    required String code,
    required String objectName,
    required String locationText,
  }) async {
    if (objectName.trim().isEmpty || locationText.trim().isEmpty) {
      throw const FamilySyncException('物品名称和位置都不能为空');
    }
    await _rpc('family_add_memory', {
      'p_pairing_code': code,
      'p_id': const Uuid().v4(),
      'p_object_name': objectName.trim(),
      'p_location_text': locationText.trim(),
    });
  }

  Future<FamilySnapshot> loadSnapshot(String code) async {
    final data = await _rpc('family_snapshot', {'p_pairing_code': code});
    if (data is! Map) throw const FamilySyncException('家属数据格式无效');
    return FamilySnapshot.fromJson(data.cast<String, dynamic>());
  }

  /// Best-effort background sync for the elder device. Local writes remain
  /// authoritative; a network failure is deliberately swallowed by callers.
  Future<bool> syncLocalData(DatabaseService database) async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('family_pairing_code')?.trim() ?? '';
    if (code.isEmpty) return false;

    final shareMemories = prefs.getBool('family_share_memories') ?? false;
    final reminders = await database.getUpcomingReminders();
    final memories = await database.listObjectMemories();
    final medications = await database.listMedications();
    for (final reminder in reminders) {
      await syncReminder(code, reminder);
    }
    for (final memory in memories) {
      await syncMemory(code, memory, shared: shareMemories);
    }
    for (final medication in medications) {
      await syncMedication(code, medication);
    }
    return true;
  }

  /// Pulls additions made by a family member onto the elder's local device.
  /// New reminders are persisted locally and scheduled as Android notices;
  /// existing local records remain authoritative after the normal upload.
  Future<bool> pullRemoteData(
    DatabaseService database,
    NotificationService notifications,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('family_pairing_code')?.trim() ?? '';
    if (code.isEmpty) return false;

    final snapshot = await loadSnapshot(code);
    for (final remote in snapshot.reminders) {
      if (remote.id.isEmpty || await database.getReminder(remote.id) != null) {
        continue;
      }
      final status = ReminderStatus.values.where(
        (value) => value.name == remote.status,
      );
      final reminderStatus =
          status.isEmpty ? ReminderStatus.pending : status.first;
      var reminder = Reminder(
        id: remote.id,
        content: remote.content,
        scheduledAt: remote.scheduledAt.toLocal(),
        timezone: DateTime.now().timeZoneName,
        status: reminderStatus,
        notificationStatus: NotificationStatus.waiting,
        notificationId: notifications.stableNotificationId(remote.id),
        idempotencyKey: 'family-${remote.id}',
        createdAt: remote.updatedAt.toLocal(),
        updatedAt: remote.updatedAt.toLocal(),
      );
      if (reminder.status == ReminderStatus.pending &&
          reminder.scheduledAt.isAfter(DateTime.now())) {
        final scheduled = await notifications.schedule(reminder);
        reminder = reminder.copyWith(
          notificationStatus: scheduled
              ? NotificationStatus.scheduled
              : NotificationStatus.failed,
          updatedAt: DateTime.now(),
        );
      }
      await database.upsertReminder(reminder);
    }

    for (final remote in snapshot.memories) {
      if (remote.id.isEmpty) continue;
      await database.upsertObjectMemory(
        ObjectMemory(
          id: remote.id,
          objectName: remote.objectName,
          locationText: remote.locationText,
          createdAt: remote.updatedAt.toLocal(),
          updatedAt: remote.updatedAt.toLocal(),
        ),
      );
    }

    for (final remote in snapshot.medications) {
      if (remote.id.isEmpty || remote.displayName.isEmpty) continue;
      final local = await database.getMedication(remote.id);
      if (local != null &&
          !remote.updatedAt.toLocal().isAfter(local.updatedAt)) {
        continue;
      }
      if (local != null) await notifications.cancelMedication(local);
      final medication = MedicationRecord(
        id: remote.id,
        displayName: remote.displayName,
        scheduleText: _medicationSchedule(remote.timeMinutes),
        timeMinutes: remote.timeMinutes,
        isEnabled: remote.isEnabled,
        createdAt: local?.createdAt ?? remote.updatedAt.toLocal(),
        updatedAt: remote.updatedAt.toLocal(),
      );
      await database.upsertMedication(medication);
      if (medication.isEnabled) {
        await notifications.scheduleDailyMedication(medication);
      }
    }
    return true;
  }

  String _medicationSchedule(int minutes) {
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '每天 $hour:$minute';
  }

  Future<dynamic> _rpc(String function, Map<String, dynamic> body) async {
    final response = await http
        .post(
          Uri.parse('$_url/rest/v1/rpc/$function'),
          headers: {
            'apikey': _key,
            'Authorization': 'Bearer $_key',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['message'] is String) {
          detail = decoded['message'] as String;
        }
      } catch (_) {}
      throw FamilySyncException('Supabase ${response.statusCode}: $detail');
    }
    if (response.body.trim().isEmpty) return null;
    return jsonDecode(response.body);
  }
}

class FamilySyncException implements Exception {
  const FamilySyncException(this.message);

  final String message;

  @override
  String toString() => message;
}
