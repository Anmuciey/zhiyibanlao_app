import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();
  Database? _db;

  Database get db {
    final value = _db;
    if (value == null) {
      throw StateError('DatabaseService.initialize() not called');
    }
    return value;
  }

  Future<void> initialize() async {
    if (_db != null) return;
    final root = await getDatabasesPath();
    final path = p.join(root, 'zhiyi.db');
    _db = await openDatabase(
      path,
      version: 2,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE reminders (
            id TEXT PRIMARY KEY,
            content TEXT NOT NULL,
            scheduled_at TEXT NOT NULL,
            timezone TEXT NOT NULL,
            status TEXT NOT NULL,
            notification_status TEXT NOT NULL,
            notification_id INTEGER,
            idempotency_key TEXT NOT NULL UNIQUE,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            completed_at TEXT,
            cancelled_at TEXT
          )
        ''');
        await database.execute('''
          CREATE TABLE object_memories (
            id TEXT PRIMARY KEY,
            object_name TEXT NOT NULL UNIQUE,
            location_text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE medication_records (
            id TEXT PRIMARY KEY,
            display_name TEXT NOT NULL,
            schedule_text TEXT NOT NULL,
            time_minutes INTEGER,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            location_text TEXT,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE medication_checkins (
            id TEXT PRIMARY KEY,
            medication_id TEXT NOT NULL,
            scheduled_date TEXT NOT NULL,
            confirmation_status TEXT NOT NULL,
            confirmed_at TEXT,
            UNIQUE(medication_id, scheduled_date)
          )
        ''');
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute(
            'ALTER TABLE medication_records ADD COLUMN time_minutes INTEGER',
          );
          await database.execute(
            'ALTER TABLE medication_records ADD COLUMN is_enabled INTEGER NOT NULL DEFAULT 1',
          );
        }
      },
    );
  }

  Future<List<Reminder>> getPendingReminders() async {
    final rows = await db.query(
      'reminders',
      where: 'status = ?',
      whereArgs: [ReminderStatus.pending.name],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<List<Reminder>> getTodayReminders() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    final rows = await db.query(
      'reminders',
      where: 'scheduled_at >= ? AND scheduled_at < ? AND status != ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        end.toUtc().toIso8601String(),
        ReminderStatus.cancelled.name,
      ],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<List<Reminder>> getUpcomingReminders() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final rows = await db.query(
      'reminders',
      where: 'scheduled_at >= ? AND status != ?',
      whereArgs: [
        start.toUtc().toIso8601String(),
        ReminderStatus.cancelled.name,
      ],
      orderBy: 'scheduled_at ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<Reminder?> getReminder(String id) async {
    final rows = await db.query(
      'reminders',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Reminder.fromMap(rows.first);
  }

  Future<bool> insertReminder(Reminder reminder) async {
    try {
      await db.insert(
        'reminders',
        reminder.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return true;
    } on DatabaseException {
      return false;
    }
  }

  Future<void> upsertReminder(Reminder reminder) async {
    await db.insert(
      'reminders',
      reminder.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateReminder(Reminder reminder) async {
    await db.update(
      'reminders',
      reminder.toMap(),
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<void> upsertObjectMemory(ObjectMemory memory) async {
    await db.insert(
      'object_memories',
      memory.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ObjectMemory>> listObjectMemories() async {
    final rows = await db.query('object_memories', orderBy: 'updated_at DESC');
    return rows.map(ObjectMemory.fromMap).toList();
  }

  Future<ObjectMemory?> findObject(String name) async {
    final rows = await db.query(
      'object_memories',
      where: 'object_name LIKE ?',
      whereArgs: ['%$name%'],
      limit: 1,
    );
    return rows.isEmpty ? null : ObjectMemory.fromMap(rows.first);
  }

  Future<void> deleteObject(String id) async {
    await db.delete('object_memories', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addMedication(MedicationRecord medication) async {
    await db.insert('medication_records', medication.toMap());
  }

  Future<MedicationRecord?> getMedication(String id) async {
    final rows = await db.query(
      'medication_records',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : MedicationRecord.fromMap(rows.first);
  }

  Future<void> upsertMedication(MedicationRecord medication) async {
    await db.insert(
      'medication_records',
      medication.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateMedication(MedicationRecord medication) async {
    await db.update(
      'medication_records',
      medication.toMap(),
      where: 'id = ?',
      whereArgs: [medication.id],
    );
  }

  Future<List<MedicationRecord>> listMedications() async {
    final rows = await db.query(
      'medication_records',
      orderBy: 'updated_at DESC',
    );
    return rows.map(MedicationRecord.fromMap).toList();
  }

  Future<void> deleteMedication(String id) async {
    await db.delete('medication_records', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAll() async {
    final batch = db.batch();
    batch.delete('medication_checkins');
    batch.delete('medication_records');
    batch.delete('object_memories');
    batch.delete('reminders');
    await batch.commit(noResult: true);
  }
}
