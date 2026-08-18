import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/database/database_service.dart';
import '../../core/notification/notification_service.dart';
import '../../core/sync/supabase_family_service.dart';
import '../../core/theme/app_theme.dart';

class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key, required this.database});

  final DatabaseService database;

  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  static const _codeKey = 'family_pairing_code';
  static const _shareKey = 'family_share_memories';

  final _codeController = TextEditingController();
  final _service = SupabaseFamilyService.instance;
  FamilySnapshot? _snapshot;
  bool _shareMemories = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadLocalSettings();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_codeKey) ?? '';
    if (!mounted) return;
    setState(() {
      _codeController.text = code;
      _shareMemories = prefs.getBool(_shareKey) ?? false;
    });
  }

  Future<void> _createPairingCode() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('display_name') ?? '老人';
      final pairing = await _service.createElderAccount(name);
      await prefs.setString(_codeKey, pairing.code);
      if (!mounted) return;
      setState(() => _codeController.text = pairing.code);
      _showMessage('邀请码已生成：${pairing.code}');
    } catch (error) {
      if (mounted) _showMessage('生成失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncToCloud() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('请先生成邀请码');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.syncLocalData(widget.database);
      await _service.pullRemoteData(
        widget.database,
        NotificationService.instance,
      );
      _showMessage('今日数据已同步');
    } catch (error) {
      _showMessage('同步失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadFamilySnapshot() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('请输入邀请码');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _refreshSnapshot(code);
    } catch (error) {
      _showMessage('读取失败：请检查邀请码或网络');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshSnapshot(String code) async {
    final snapshot = await _service.loadSnapshot(code);
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
  }

  Future<void> _addRemoteReminder() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('请先输入邀请码');
      return;
    }
    final draft = await _showReminderDialog();
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.addRemoteReminder(
        code: code,
        content: draft.content,
        scheduledAt: draft.scheduledAt,
      );
      await _refreshSnapshot(code);
      _showMessage('提醒已添加到老人端');
    } catch (error) {
      _showMessage('添加提醒失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addRemoteMemory() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('请先输入邀请码');
      return;
    }
    final draft = await _showMemoryDialog();
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.addRemoteMemory(
        code: code,
        objectName: draft.objectName,
        locationText: draft.locationText,
      );
      await _refreshSnapshot(code);
      _showMessage('生活记忆已添加到老人端');
    } catch (error) {
      _showMessage('添加生活记忆失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveRemoteMedication([FamilyMedication? medication]) async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      _showMessage('请先输入邀请码');
      return;
    }
    final draft = await showDialog<_FamilyMedicationDraft>(
      context: context,
      builder: (_) => _FamilyMedicationDialog(initial: medication),
    );
    if (draft == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _service.saveRemoteMedication(
        code: code,
        id: medication?.id,
        displayName: draft.displayName,
        timeMinutes: draft.time.hour * 60 + draft.time.minute,
        isEnabled: draft.isEnabled,
      );
      await _refreshSnapshot(code);
      _showMessage(medication == null ? '用药提醒已添加' : '用药提醒已修改');
    } catch (error) {
      _showMessage('保存用药提醒失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_FamilyReminderDraft?> _showReminderDialog() {
    return showDialog<_FamilyReminderDraft>(
      context: context,
      builder: (_) => const _FamilyReminderDialog(),
    );
  }

  Future<_FamilyMemoryDraft?> _showMemoryDialog() {
    return showDialog<_FamilyMemoryDraft>(
      context: context,
      builder: (_) => const _FamilyMemoryDialog(),
    );
  }

  Future<void> _setSharing(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_shareKey, value);
    if (!mounted) return;
    setState(() => _shareMemories = value);
    unawaited(_service.syncLocalData(widget.database).catchError((_) => false));
    _showMessage(value ? '已允许同步生活记忆' : '已停止同步生活记忆');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('家属查看')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        children: [
          _sectionTitle('老人端：生成并同步'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('把邀请码发给家属。家属可以查看数据、代为新增普通提醒和生活记忆，并维护每日用药提醒。',
                      style: TextStyle(fontSize: 17)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          _codeController.text.isEmpty
                              ? '尚未生成邀请码'
                              : _codeController.text,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      FilledButton.tonal(
                        onPressed: _busy ? null : _createPairingCode,
                        child: const Text('生成'),
                      ),
                    ],
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _shareMemories,
                    onChanged: _busy ? null : _setSharing,
                    title: const Text('同步生活记忆'),
                    subtitle: const Text('关闭后，家属看不到物品位置记忆'),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _syncToCloud,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: const Text('同步今日数据'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _sectionTitle('家属端：查看与协助'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: '输入邀请码',
                      prefixIcon: Icon(Icons.key_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _loadFamilySnapshot,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('查看老人数据'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_snapshot != null) _snapshotView(_snapshot!),
        ],
      ),
    );
  }

  Widget _snapshotView(FamilySnapshot snapshot) {
    final format = DateFormat('MM月dd日 HH:mm');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '家属代为新增',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 5),
                const Text(
                  '普通提醒和记忆只允许新增；每日用药提醒允许新增、修改时间或暂停。老人端同步后生效。',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _addRemoteReminder,
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('添加提醒'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _addRemoteMemory,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('添加记忆'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _saveRemoteMedication(),
                    icon: const Icon(Icons.medication_outlined),
                    label: const Text('添加每日用药提醒'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('${snapshot.elderName}的今日提醒',
            style: Theme.of(context).textTheme.titleLarge),
        if (snapshot.reminders.isEmpty)
          const _EmptyText('今天没有提醒')
        else
          ...snapshot.reminders.map(
            (item) => Card(
              child: ListTile(
                leading: Icon(
                  item.status == 'completed'
                      ? Icons.check_circle
                      : Icons.notifications_active_outlined,
                  color: item.status == 'completed'
                      ? AppTheme.primary
                      : AppTheme.warning,
                ),
                title: Text(item.content),
                subtitle: Text(
                  '${format.format(item.scheduledAt.toLocal())}  ·  ${item.status == 'completed' ? '已完成' : '待完成'}',
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text('每日用药提醒', style: Theme.of(context).textTheme.titleLarge),
        if (snapshot.medications.isEmpty)
          const _EmptyText('尚未设置每日用药提醒')
        else
          ...snapshot.medications.map(
            (item) => Card(
              child: ListTile(
                leading: Icon(
                  item.isEnabled
                      ? Icons.medication
                      : Icons.notifications_off_outlined,
                  color: item.isEnabled ? AppTheme.primary : Colors.grey,
                ),
                title: Text(item.displayName),
                subtitle: Text(
                  '每天 ${(item.timeMinutes ~/ 60).toString().padLeft(2, '0')}:${(item.timeMinutes % 60).toString().padLeft(2, '0')} · ${item.isEnabled ? '提醒中' : '已暂停'}',
                ),
                trailing: IconButton(
                  tooltip: '修改',
                  onPressed: _busy ? null : () => _saveRemoteMedication(item),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text('已授权的生活记忆', style: Theme.of(context).textTheme.titleLarge),
        if (snapshot.memories.isEmpty)
          const _EmptyText('老人尚未共享生活记忆')
        else
          ...snapshot.memories.map(
            (item) => Card(
              child: ListTile(
                leading:
                    const Icon(Icons.bookmark_outline, color: AppTheme.primary),
                title: Text(item.objectName),
                subtitle: Text('位置：${item.locationText}'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

class _EmptyText extends StatelessWidget {
  const _EmptyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child:
            Text(text, style: const TextStyle(color: AppTheme.textSecondary)),
      );
}

class _FamilyReminderDraft {
  const _FamilyReminderDraft({
    required this.content,
    required this.scheduledAt,
  });

  final String content;
  final DateTime scheduledAt;
}

class _FamilyMemoryDraft {
  const _FamilyMemoryDraft({
    required this.objectName,
    required this.locationText,
  });

  final String objectName;
  final String locationText;
}

class _FamilyMedicationDraft {
  const _FamilyMedicationDraft({
    required this.displayName,
    required this.time,
    required this.isEnabled,
  });

  final String displayName;
  final TimeOfDay time;
  final bool isEnabled;
}

class _FamilyMedicationDialog extends StatefulWidget {
  const _FamilyMedicationDialog({this.initial});
  final FamilyMedication? initial;

  @override
  State<_FamilyMedicationDialog> createState() =>
      _FamilyMedicationDialogState();
}

class _FamilyMedicationDialogState extends State<_FamilyMedicationDialog> {
  late final TextEditingController _name;
  late TimeOfDay _time;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.displayName ?? '');
    final minutes = widget.initial?.timeMinutes ?? 8 * 60;
    _time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    _enabled = widget.initial?.isEnabled ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      _FamilyMedicationDraft(
        displayName: name,
        time: _time,
        isEnabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? '添加每日用药提醒' : '修改每日用药提醒'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '药品名称',
                hintText: '例如：降压药',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('每天提醒时间'),
              trailing: TextButton(
                onPressed: _pickTime,
                child: Text(_time.format(context)),
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('启用提醒'),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(onPressed: _submit, child: const Text('保存')),
        ],
      );
}

/// Owns its text controllers and date/time state for the whole dialog route.
/// Keeping this state out of the parent page prevents a Navigator.pop +
/// controller-dispose race while Flutter is deactivating inherited widgets.
class _FamilyReminderDialog extends StatefulWidget {
  const _FamilyReminderDialog();

  @override
  State<_FamilyReminderDialog> createState() => _FamilyReminderDialogState();
}

class _FamilyReminderDialogState extends State<_FamilyReminderDialog> {
  late final TextEditingController _contentController;
  late DateTime _date;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController();
    final initial = DateTime.now().add(const Duration(hours: 1));
    _date = DateTime(initial.year, initial.month, initial.day);
    _time = TimeOfDay.fromDateTime(initial);
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: DateTime(now.year + 2),
    );
    if (!mounted || picked == null) return;
    setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (!mounted || picked == null) return;
    setState(() => _time = picked);
  }

  void _submit() {
    final content = _contentController.text.trim();
    if (content.isEmpty) return;
    Navigator.of(context).pop(
      _FamilyReminderDraft(
        content: content,
        scheduledAt: DateTime(
          _date.year,
          _date.month,
          _date.day,
          _time.hour,
          _time.minute,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('给老人添加提醒'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _contentController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '提醒内容',
                hintText: '例如：吃药、取快递',
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('日期'),
              trailing: TextButton(
                onPressed: _pickDate,
                child: Text('${_date.month}/${_date.day}'),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('时间'),
              trailing: TextButton(
                onPressed: _pickTime,
                child: Text(_time.format(context)),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('添加')),
      ],
    );
  }
}

class _FamilyMemoryDialog extends StatefulWidget {
  const _FamilyMemoryDialog();

  @override
  State<_FamilyMemoryDialog> createState() => _FamilyMemoryDialogState();
}

class _FamilyMemoryDialogState extends State<_FamilyMemoryDialog> {
  late final TextEditingController _objectController;
  late final TextEditingController _locationController;

  @override
  void initState() {
    super.initState();
    _objectController = TextEditingController();
    _locationController = TextEditingController();
  }

  @override
  void dispose() {
    _objectController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _submit() {
    final objectName = _objectController.text.trim();
    final locationText = _locationController.text.trim();
    if (objectName.isEmpty || locationText.isEmpty) return;
    Navigator.of(context).pop(
      _FamilyMemoryDraft(
        objectName: objectName,
        locationText: locationText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('给老人添加生活记忆'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _objectController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '物品名称',
              hintText: '例如：公交卡',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(
              labelText: '放置位置',
              hintText: '例如：蓝色外套口袋',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('添加')),
      ],
    );
  }
}
