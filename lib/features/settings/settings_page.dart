import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/database/database_service.dart';
import '../../core/database/data_reset.dart';
import '../../core/notification/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../family/family_page.dart';
import '../medications/medications_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String name = '您好';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => name = prefs.getString('display_name') ?? '您好');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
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
                  Icons.person_rounded,
                  color: AppTheme.primary,
                  size: 31,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '我的',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  Text(
                    '设置与隐私',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          _tile(Icons.person_outline, '个人称呼', name, () async {
            final value = await _editName();
            if (value == null || value.trim().isEmpty) return;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('display_name', value.trim());
            if (!mounted) return;
            setState(() => name = value.trim());
          }),
          _tile(
            Icons.notifications_active_outlined,
            '提醒权限',
            '检查并申请通知权限',
            () async {
              final ok = await widget.notifications.requestPermission();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(ok ? '提醒权限已允许。' : '提醒权限没有开启。')),
              );
            },
          ),
          _tile(Icons.medication_outlined, '生活用药记录', '查看已经保存的安排', () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MedicationsPage(
                  database: widget.database,
                  notifications: widget.notifications,
                ),
              ),
            );
          }),
          _tile(
            Icons.family_restroom_outlined,
            '家属查看',
            '生成邀请码并查看家属只读数据',
            () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FamilyPage(database: widget.database),
                ),
              );
            },
          ),
          _tile(Icons.text_fields, '文字大小', '跟随系统设置', () {}),
          _tile(Icons.lock_outline, '隐私说明', '数据优先保存在本机', () => _showPrivacy()),
          _tile(
            Icons.delete_outline,
            '清除全部数据',
            '此操作无法恢复',
            () => _confirmClear(),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final destructive = title == '清除全部数据';
    final color = destructive ? AppTheme.warning : AppTheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 10,
          ),
          minVerticalPadding: 12,
          leading: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, size: 29, color: color),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: destructive ? AppTheme.warning : AppTheme.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              subtitle,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 17,
              ),
            ),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: color, size: 29),
          onTap: onTap,
        ),
      ),
    );
  }

  Future<String?> _editName() async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initialName: name == '您好' ? '' : name),
    );
    return value;
  }

  Future<void> _showPrivacy() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('隐私说明'),
        content: const Text(
          '智忆伴老第一版只保存称呼、提醒、物品位置和用户主动录入的生活用药安排。麦克风仅在主动使用语音功能时工作。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除全部数据？'),
        content: const Text('这会删除您在智忆伴老保存的全部内容，之后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await clearAllLocalData(widget.database, widget.notifications);
    if (!mounted) return;
    setState(() => name = '您好');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      const SnackBar(content: Text('本机数据、提醒和家属配对已清除。')),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initialName});

  final String initialName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('怎么称呼您？'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: '例如：张爷爷'),
        onSubmitted: (_) => Navigator.pop(context, _controller.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}
