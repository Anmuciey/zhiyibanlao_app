import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'core/database/database_service.dart';
import 'core/notification/notification_service.dart';
import 'core/sync/supabase_family_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = DatabaseService.instance;
  await database.initialize();

  final notifications = NotificationService.instance;
  await notifications.initialize();
  await notifications.restorePendingReminders(database);

  runApp(ZhiyiApp(database: database, notifications: notifications));
  unawaited(_syncFamilyData(database, notifications));
}

Future<void> _syncFamilyData(
  DatabaseService database,
  NotificationService notifications,
) async {
  try {
    await SupabaseFamilyService.instance.syncLocalData(database);
    await SupabaseFamilyService.instance.pullRemoteData(database, notifications);
  } catch (_) {
    // Cloud sync is best effort; local reminders remain usable offline.
  }
}
