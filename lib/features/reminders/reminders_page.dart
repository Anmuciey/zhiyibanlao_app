import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reminder_card.dart';
import 'reminder_service.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({
    super.key,
    required this.database,
    required this.notifications,
    this.refreshToken = 0,
  });

  final DatabaseService database;
  final NotificationService notifications;
  final int refreshToken;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  late final ReminderService _service;
  late Future<List<Reminder>> _future;
  final Set<String> _busyReminderIds = <String>{};
  bool _showCompleted = false;

  @override
  void initState() {
    super.initState();
    _service = ReminderService(widget.database, widget.notifications);
    _load();
  }

  void _load() {
    _future = widget.database.getUpcomingReminders();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _load();
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    _reload();
    await _future;
  }

  Future<void> _completeReminder(Reminder reminder) async {
    if (_busyReminderIds.contains(reminder.id)) return;
    setState(() => _busyReminderIds.add(reminder.id));
    try {
      await _service.complete(reminder);
    } finally {
      if (mounted) {
        setState(() {
          _busyReminderIds.remove(reminder.id);
          _load();
        });
      }
    }
  }

  Future<void> _delayReminder(Reminder reminder) async {
    if (_busyReminderIds.contains(reminder.id)) return;
    setState(() => _busyReminderIds.add(reminder.id));
    try {
      await _service.delay(reminder, const Duration(minutes: 10));
    } finally {
      if (mounted) {
        setState(() {
          _busyReminderIds.remove(reminder.id);
          _load();
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant RemindersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 30),
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppTheme.softGreen,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    color: AppTheme.primary,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '提醒',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    Text(
                      '今天及之后',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            FutureBuilder<List<Reminder>>(
              future: _future,
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <Reminder>[];
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(36),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (items.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            color: AppTheme.primary,
                            size: 42,
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              '今天及之后还没有提醒。\n有事情时，去首页告诉我。',
                              style: TextStyle(fontSize: 20, height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final activeItems = items
                    .where((item) => item.status != ReminderStatus.completed)
                    .toList();
                final completedItems = items
                    .where((item) => item.status == ReminderStatus.completed)
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (activeItems.isNotEmpty) ...[
                      Text(
                        '待完成${activeItems.length > 1 ? '（${activeItems.length}）' : ''}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (final item in activeItems) ...[
                      ReminderCard(
                        reminder: item,
                        busy: _busyReminderIds.contains(item.id),
                        onComplete: () {
                          unawaited(_completeReminder(item));
                        },
                        onDelay: () {
                          unawaited(_delayReminder(item));
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (activeItems.isEmpty && completedItems.isNotEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            '今天待完成的提醒已经清空。',
                            style: TextStyle(fontSize: 20),
                          ),
                        ),
                      ),
                    if (completedItems.isNotEmpty) ...[
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          initiallyExpanded: _showCompleted,
                          onExpansionChanged: (expanded) {
                            setState(() => _showCompleted = expanded);
                          },
                          leading: const Icon(
                            Icons.archive_outlined,
                            color: AppTheme.primary,
                          ),
                          title: Text('已完成（${completedItems.length}）'),
                          subtitle: const Text('已归档，点击查看完成记录'),
                          children: [
                            for (final item in completedItems) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                child: ReminderCard(
                                  reminder: item,
                                  busy: _busyReminderIds.contains(item.id),
                                  onComplete: () {},
                                  onDelay: () {},
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
