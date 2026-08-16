import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/models.dart';
import '../theme/app_theme.dart';

class ReminderCard extends StatelessWidget {
  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onComplete,
    required this.onDelay,
    this.busy = false,
  });

  final Reminder reminder;
  final VoidCallback onComplete;
  final VoidCallback onDelay;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final completed = reminder.status == ReminderStatus.completed;
    final accent = completed ? AppTheme.primary : AppTheme.warning;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(width: 7, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            completed
                                ? Icons.check_rounded
                                : Icons.schedule_rounded,
                            color: accent,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('HH:mm')
                                    .format(reminder.scheduledAt),
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 31,
                                  height: 1.05,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                reminder.content,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        Icon(
                          completed
                              ? Icons.check_circle_outline_rounded
                              : Icons.hourglass_bottom_rounded,
                          color: accent,
                          size: 21,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          completed ? '已完成' : '待完成',
                          style: TextStyle(
                            color: accent,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (!completed) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 15),
                        child: Divider(height: 1),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: busy ? null : onComplete,
                              icon: const Icon(Icons.check_rounded, size: 25),
                              label: const Text('完成'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: busy ? null : onDelay,
                              icon:
                                  const Icon(Icons.schedule_rounded, size: 23),
                              label: const FittedBox(child: Text('延后10分钟')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
