import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';
import '../../core/sync/supabase_family_service.dart';
import 'medication_service.dart';

class MedicationsPage extends StatefulWidget {
  const MedicationsPage({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<MedicationsPage> createState() => _MedicationsPageState();
}

class _MedicationsPageState extends State<MedicationsPage> {
  late Future<List<MedicationRecord>> _future;
  late final MedicationService _service;

  @override
  void initState() {
    super.initState();
    _service = MedicationService(widget.database, widget.notifications);
    _load();
  }

  void _load() => _future = widget.database.listMedications();

  Future<void> _refresh() async {
    setState(_load);
    await _future;
  }

  Future<void> _addManual() async {
    final draft = await showDialog<_MedicationDraft>(
      context: context,
      builder: (_) => const _MedicationDialog(),
    );
    if (draft == null) return;
    final result = await _service.create(
      displayName: draft.name,
      timeMinutes: draft.time.hour * 60 + draft.time.minute,
    );
    await _afterSave(result);
  }

  Future<void> _edit(MedicationRecord medication) async {
    final draft = await showDialog<_MedicationDraft>(
      context: context,
      builder: (_) => _MedicationDialog(initial: medication),
    );
    if (draft == null) return;
    final result = await _service.update(
      medication,
      displayName: draft.name,
      timeMinutes: draft.time.hour * 60 + draft.time.minute,
      isEnabled: draft.isEnabled,
    );
    await _afterSave(result);
  }

  Future<void> _afterSave(MedicationSaveResult result) async {
    if (!result.isSuccess) {
      _message(result.error ?? '保存失败');
      await _refresh();
      return;
    }
    _message('每日用药提醒已保存');
    await _syncAndRefresh();
  }

  Future<void> _syncAndRefresh() async {
    unawaited(
      SupabaseFamilyService.instance
          .syncLocalData(widget.database)
          .catchError((_) => false),
    );
    await _refresh();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('每日用药提醒')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addManual,
        icon: const Icon(Icons.add),
        label: const Text('手动添加'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: const Text(
                  '语音添加请回到首页点击“和我说”，例如说“每天晚上八点提醒我吃降压药”。这里也可以手动添加或修改已经确定的安排；不判断药量，也不建议停药或换药。',
                  style: TextStyle(fontSize: 17, height: 1.5),
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<MedicationRecord>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data ?? const <MedicationRecord>[];
                if (items.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '还没有用药提醒。\n语音请使用首页“和我说”，也可以点击右下角手动添加。',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20, height: 1.5),
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final item = items[index];
                    return Card(
                      child: ListTile(
                        minVerticalPadding: 18,
                        leading: Icon(item.isEnabled
                            ? Icons.medication
                            : Icons.notifications_off_outlined),
                        title: Text(
                          item.displayName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          item.timeMinutes == null
                              ? '${item.scheduleText}\n旧记录尚未设置提醒时间'
                              : '${item.scheduleText} · ${item.isEnabled ? '提醒中' : '已暂停'}',
                          style: const TextStyle(fontSize: 17, height: 1.5),
                        ),
                        trailing: IconButton(
                          tooltip: '修改或暂停',
                          onPressed: () => _edit(item),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicationDraft {
  const _MedicationDraft({
    required this.name,
    required this.time,
    required this.isEnabled,
  });
  final String name;
  final TimeOfDay time;
  final bool isEnabled;
}

class _MedicationDialog extends StatefulWidget {
  const _MedicationDialog({this.initial});
  final MedicationRecord? initial;

  @override
  State<_MedicationDialog> createState() => _MedicationDialogState();
}

class _MedicationDialogState extends State<_MedicationDialog> {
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
    if (_name.text.trim().isEmpty) return;
    Navigator.pop(
      context,
      _MedicationDraft(
        name: _name.text.trim(),
        time: _time,
        isEnabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? '添加每日用药提醒' : '修改用药提醒'),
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
            const SizedBox(height: 12),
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
