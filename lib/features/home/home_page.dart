import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reminder_card.dart';
import '../assistant/assistant_page.dart';
import '../reminders/reminder_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ReminderService _service;
  late Future<List<Reminder>> _future;
  final Set<String> _busyReminderIds = <String>{};

  @override
  void initState() {
    super.initState();
    _service = ReminderService(widget.database, widget.notifications);
    _reload();
  }

  void _reload() {
    _future = widget.database.getTodayReminders();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(_reload);
    await _future;
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) return '早上好';
    if (hour < 14) return '中午好';
    if (hour < 19) return '下午好';
    return '晚上好';
  }

  Future<void> _openAssistant() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssistantPage(
          database: widget.database,
          notifications: widget.notifications,
        ),
      ),
    );
    if (mounted) setState(_reload);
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
          _reload();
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
          _reload();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '智忆伴老',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
            const SizedBox(height: 22),
            FutureBuilder<List<Reminder>>(
              future: _future,
              builder: (context, snapshot) {
                final reminders = snapshot.data ?? const <Reminder>[];
                final pending = reminders
                    .where((r) => r.status == ReminderStatus.pending)
                    .length;
                return Container(
                  padding: const EdgeInsets.fromLTRB(22, 23, 18, 22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFDFBF5), AppTheme.softGreen],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Stack(
                    children: [
                      const Positioned(
                        right: 2,
                        top: 2,
                        child: Icon(
                          Icons.eco_rounded,
                          size: 62,
                          color: Color(0x553F6B57),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 54),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _greeting(),
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                            const SizedBox(height: 9),
                            Text.rich(
                              TextSpan(
                                style: Theme.of(context).textTheme.bodyLarge,
                                children: [
                                  const TextSpan(text: '今天还有 '),
                                  TextSpan(
                                    text: '$pending',
                                    style: TextStyle(
                                      color: pending == 0
                                          ? AppTheme.primary
                                          : AppTheme.warning,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const TextSpan(text: ' 件事'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            _assistantEntry(),
            const SizedBox(height: 24),
            Row(
              children: [
                Text('今天的提醒', style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                const Icon(
                  Icons.notifications_active_outlined,
                  color: AppTheme.primary,
                ),
              ],
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<Reminder>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return _messageCard('刚才没有读取成功', '下拉页面可以再试一次。');
                }
                final reminders = snapshot.data ?? const <Reminder>[];
                if (reminders.isEmpty) {
                  return _messageCard('今天很轻松', '有事情需要记，直接告诉我。');
                }
                return Column(
                  children: [
                    for (final reminder in reminders) ...[
                      ReminderCard(
                        reminder: reminder,
                        busy: _busyReminderIds.contains(reminder.id),
                        onComplete: () {
                          unawaited(_completeReminder(reminder));
                        },
                        onDelay: () {
                          unawaited(_delayReminder(reminder));
                        },
                      ),
                      const SizedBox(height: 14),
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

  Widget _assistantEntry() {
    return Semantics(
      button: true,
      label: '和智忆伴老说话',
      child: Material(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          onTap: _openAssistant,
          borderRadius: BorderRadius.circular(26),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 17,
            ),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    size: 38,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 17),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '和我说',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        '提醒、找东西，都可以告诉我',
                        style: TextStyle(
                          color: Color(0xFFEAF3EE),
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: 34,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _messageCard(String title, String detail) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(
                color: AppTheme.softGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.light_mode_outlined,
                color: AppTheme.primary,
                size: 28,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(detail, style: const TextStyle(fontSize: 18)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
