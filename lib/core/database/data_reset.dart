import 'package:shared_preferences/shared_preferences.dart';

import '../notification/notification_service.dart';
import 'database_service.dart';

/// Removes all data kept on this device and cancels every local reminder.
/// Cloud rows are not deleted; clearing the pairing prevents them from being
/// pulled back automatically after the reset.
Future<void> clearAllLocalData(
  DatabaseService database,
  NotificationService notifications,
) async {
  await notifications.cancelAll();
  await database.clearAll();
  final preferences = await SharedPreferences.getInstance();
  await preferences.remove('display_name');
  await preferences.remove('family_pairing_code');
  await preferences.remove('family_elder_id');
  await preferences.remove('family_share_memories');
}
