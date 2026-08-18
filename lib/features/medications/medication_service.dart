import 'package:uuid/uuid.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';

class MedicationService {
  MedicationService(this.database, this.notifications);

  final DatabaseService database;
  final NotificationService notifications;

  Future<MedicationSaveResult> create({
    required String displayName,
    required int timeMinutes,
  }) async {
    final name = _safeName(displayName);
    if (name.isEmpty) return const MedicationSaveResult.error('请填写药品名称');
    if (timeMinutes < 0 || timeMinutes >= 24 * 60) {
      return const MedicationSaveResult.error('用药时间无效');
    }
    final now = DateTime.now();
    final medication = MedicationRecord(
      id: const Uuid().v4(),
      displayName: name,
      scheduleText: formatSchedule(timeMinutes),
      timeMinutes: timeMinutes,
      createdAt: now,
      updatedAt: now,
    );
    await database.upsertMedication(medication);
    final scheduled = await notifications.scheduleDailyMedication(medication);
    return scheduled
        ? MedicationSaveResult.success(medication)
        : const MedicationSaveResult.error('记录已保存，但系统未能安排通知，请检查提醒权限');
  }

  Future<MedicationSaveResult> update(
    MedicationRecord medication, {
    required String displayName,
    required int timeMinutes,
    required bool isEnabled,
  }) async {
    final name = _safeName(displayName);
    if (name.isEmpty) return const MedicationSaveResult.error('请填写药品名称');
    await notifications.cancelMedication(medication);
    final updated = medication.copyWith(
      displayName: name,
      scheduleText: formatSchedule(timeMinutes),
      timeMinutes: timeMinutes,
      isEnabled: isEnabled,
      updatedAt: DateTime.now(),
    );
    await database.updateMedication(updated);
    if (!isEnabled) return MedicationSaveResult.success(updated);
    final scheduled = await notifications.scheduleDailyMedication(updated);
    return scheduled
        ? MedicationSaveResult.success(updated)
        : const MedicationSaveResult.error('修改已保存，但系统未能安排通知，请检查提醒权限');
  }

  Future<void> delete(MedicationRecord medication) async {
    await notifications.cancelMedication(medication);
    await database.deleteMedication(medication.id);
  }

  static String formatSchedule(int minutes) {
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '每天 $hour:$minute';
  }

  String _safeName(String value) => value
      .trim()
      .replaceFirst(RegExp(r'^(?:每天)?(?:请)?(?:记得)?(?:提醒我)?(?:吃|服用|服|用)'), '')
      .replaceFirst(RegExp(r'(?:了|吧)$'), '')
      .trim();
}

class MedicationSaveResult {
  const MedicationSaveResult._({this.medication, this.error});
  const MedicationSaveResult.error(String message) : this._(error: message);
  factory MedicationSaveResult.success(MedicationRecord medication) =>
      MedicationSaveResult._(medication: medication);

  final MedicationRecord? medication;
  final String? error;
  bool get isSuccess => medication != null;
}
