import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/database/database_service.dart';
import 'core/notification/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_shell.dart';

class ZhiyiApp extends StatelessWidget {
  const ZhiyiApp({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '智忆伴老',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: PrivacyConsentGate(
        database: database,
        notifications: notifications,
      ),
    );
  }
}

class PrivacyConsentGate extends StatefulWidget {
  const PrivacyConsentGate({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<PrivacyConsentGate> createState() => _PrivacyConsentGateState();
}

class _PrivacyConsentGateState extends State<PrivacyConsentGate> {
  bool _loading = true;
  bool _accepted = false;

  @override
  void initState() {
    super.initState();
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _accepted = prefs.getBool('privacy_policy_accepted') ?? false;
      _loading = false;
    });
  }

  Future<void> _accept() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('privacy_policy_accepted', true);
    if (mounted) setState(() => _accepted = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_accepted) {
      return HomeShell(
        database: widget.database,
        notifications: widget.notifications,
      );
    }
    return _PrivacyConsentPage(onAccept: _accept);
  }
}

class _PrivacyConsentPage extends StatefulWidget {
  const _PrivacyConsentPage({required this.onAccept});

  final Future<void> Function() onAccept;

  @override
  State<_PrivacyConsentPage> createState() => _PrivacyConsentPageState();
}

class _PrivacyConsentPageState extends State<_PrivacyConsentPage> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('隐私保护说明')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Text('欢迎使用智忆伴老', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            const Text(
              '为了提供语音提醒、生活记忆、通知和家属查看功能，我们需要处理您主动输入的文字、语音识别结果、提醒、完成状态和您明确保存的生活记忆。\n\n麦克风只在您主动点击语音输入时使用；未开启同步时，数据主要保存在本机。开启家属查看或云端同步后，您明确授权的内容会同步到云端。',
              style: TextStyle(fontSize: 18, height: 1.65),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _showFullPolicy(context),
              icon: const Icon(Icons.description_outlined),
              label: const Text('阅读完整隐私政策'),
            ),
            const SizedBox(height: 16),
            Card(
              child: CheckboxListTile(
                value: _checked,
                onChanged: (value) => setState(() => _checked = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('我已阅读并同意《智忆伴老隐私政策》', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: _checked ? widget.onAccept : null,
                child: const Text('同意并继续', style: TextStyle(fontSize: 20)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFullPolicy(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('智忆伴老隐私政策'),
        content: const SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Text(
              '更新日期：2026年8月10日\n\n我们只在提供功能所必需的范围内处理信息，不会在后台录音，也不会出售用户信息。您主动使用语音输入时，语音会转换为文字，用于创建提醒或生活记忆；提醒、完成状态、物品位置和称呼用于展示、通知和同步。语音识别可能使用设备系统或华为服务，AI理解可能通过 Supabase Edge Function 调用智谱 GLM-4-Flash-250414。开启同步或家属查看后，您明确授权的数据会保存到云端。您可以在应用内查看、修改和删除本机数据，也可以在系统设置中关闭相关权限。\n\n完整网页：\nhttps://htmlpreview.github.io/?https://slxljespmjjnyttnrzli.supabase.co/storage/v1/object/public/legal/privacy-policy.html',
              style: TextStyle(fontSize: 16, height: 1.6),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('返回')),
        ],
      ),
    );
  }
}
