import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/ai/intent_parser.dart';
import '../../core/ai/direct_glm_intent_parser.dart';
import '../../core/ai/remote_intent_parser.dart';
import '../../core/ai/supabase_edge_intent_parser.dart';
import '../../core/database/database_service.dart';
import '../../core/database/data_reset.dart';
import '../../core/database/models.dart';
import '../../core/notification/notification_service.dart';
import '../../core/speech/speech_service.dart';
import '../../core/sync/supabase_family_service.dart';
import '../../core/theme/app_theme.dart';
import '../reminders/reminder_service.dart';
import '../medications/medication_service.dart';

class AssistantPage extends StatefulWidget {
  const AssistantPage({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final _controller = TextEditingController();
  final IntentParser _parser = isSupabaseEdgeAiBuild
      ? createSupabaseEdgeIntentParser()
      : isDirectGlmTestBuild
          ? createDirectTestIntentParser()
          : createIntentParser();
  final SpeechService _speech = SpeechService.instance;
  final SupabaseFamilyService _familySync = SupabaseFamilyService.instance;
  final Uuid _uuid = const Uuid();

  late final ReminderService _reminders;
  late final MedicationService _medications;
  String prompt = '今天想让我记什么？';
  bool busy = false;
  bool listening = false;
  ParsedIntent? pending;
  ParseSource? _lastSource;
  String parseStatus = '';
  String? _draftReminderContent;
  String _draftDayPrefix = '';
  String _draftTimePrefix = '';

  bool get _aiConfigured {
    if (isSupabaseEdgeAiBuild) {
      return isSupabaseEdgeAiConfigured;
    }
    if (isDirectGlmTestBuild) {
      return const String.fromEnvironment('GLM_DIRECT_TEST_API_KEY').isNotEmpty;
    }
    return const String.fromEnvironment('AI_PROXY_URL').isNotEmpty;
  }

  String get _configuredStatus {
    if (isSupabaseEdgeAiBuild) {
      return _aiConfigured ? 'Supabase Edge AI 已配置' : 'Edge 版未配置 AI 服务';
    }
    if (isDirectGlmTestBuild) {
      return _aiConfigured ? 'GLM 直连已配置' : '直连版未配置 GLM';
    }
    return _aiConfigured ? 'AI Proxy 已配置' : '正式版未配置 AI Proxy';
  }

  @override
  void initState() {
    super.initState();
    _reminders = ReminderService(widget.database, widget.notifications);
    _medications = MedicationService(widget.database, widget.notifications);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_speech.speak(prompt));
      }
    });
  }

  @override
  void setState(VoidCallback fn) {
    final previousPrompt = prompt;
    super.setState(fn);
    if (prompt != previousPrompt && !listening) {
      unawaited(_speech.speak(prompt));
    }
  }

  @override
  void dispose() {
    unawaited(_speech.stopSpeaking());
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (listening) {
      await _speech.stopListening();
      return;
    }

    await _speech.stopSpeaking();
    setState(() {
      listening = true;
      prompt = '正在听您说话……';
    });

    final started = await _speech.startListening(
      onPartial: (text) {
        if (!mounted || text.isEmpty) return;
        setState(() {
          _controller.text = text;
          prompt = '我听到：\n$text';
        });
      },
      onDone: (text) {
        if (!mounted) return;
        setState(() => listening = false);
        if (text == null || text.trim().isEmpty) {
          setState(() => prompt = '我没听清，请再说一次。');
          return;
        }
        _controller.text = text;
        _handle(text);
      },
      onError: (message) {
        if (!mounted) return;
        setState(() {
          listening = false;
          prompt = message;
        });
      },
    );

    if (!started && mounted) {
      setState(() => listening = false);
    }
  }

  Future<void> _handle(String text) async {
    final normalized = text.replaceAll(' ', '');

    if (pending != null) {
      if (normalized == '对' ||
          normalized == '没错' ||
          normalized == '可以' ||
          normalized == '确认') {
        await _confirm();
        return;
      }
      if (normalized == '不对' || normalized == '算了' || normalized == '取消') {
        setState(() {
          pending = null;
          _draftReminderContent = null;
          _draftDayPrefix = '';
          _draftTimePrefix = '';
          prompt = normalized == '算了' || normalized == '取消'
              ? '好的，这次不操作。'
              : '好的，哪里不对？请重新告诉我。';
        });
        return;
      }
    }

    var input = text;
    if (_draftReminderContent != null) {
      input = '$_draftDayPrefix$_draftTimePrefix$text提醒我$_draftReminderContent';
    }

    setState(() {
      busy = true;
      _lastSource = null;
      parseStatus = _aiConfigured ? '正在请求 AI…' : 'AI 未配置，使用本地解析';
    });
    final result = await _parser.parse(input, DateTime.now());
    if (!mounted) return;
    setState(() {
      busy = false;
      _lastSource = result.source;
      parseStatus = switch (result.source) {
        ParseSource.local => '本地规则快速理解',
        ParseSource.ai => isSupabaseEdgeAiBuild
            ? 'Edge AI 已理解'
            : isDirectGlmTestBuild
                ? 'GLM 已理解'
                : 'AI 服务已理解',
        ParseSource.fallback => result.sourceDetail == null
            ? 'AI 连接失败，已使用本地结果'
            : 'AI 连接失败：${result.sourceDetail}',
      };
    });

    switch (result.intent) {
      case AppIntent.createReminder:
        if (result.missingField == 'time') {
          _draftReminderContent = result.content;
          // Preserve day-period words while asking the follow-up question.
          // Without this, “明早提醒我取快递” would lose “明天早上” when
          // the user answers “八点”.
          _draftDayPrefix = normalized.contains('后天')
              ? '后天'
              : (normalized.contains('明天') ||
                      normalized.contains('明早') ||
                      normalized.contains('明晨') ||
                      normalized.contains('明晚'))
                  ? '明天'
                  : (normalized.contains('今天') ||
                          normalized.contains('今早') ||
                          normalized.contains('今晨') ||
                          normalized.contains('今晚') ||
                          normalized.contains('今夜'))
                      ? '今天'
                      : '';
          _draftTimePrefix = (normalized.contains('凌晨') ||
                  normalized.contains('明早') ||
                  normalized.contains('明晨') ||
                  normalized.contains('今早') ||
                  normalized.contains('今晨'))
              ? '早上'
              : (normalized.contains('下午')
                  ? '下午'
                  : (normalized.contains('晚上') ||
                          normalized.contains('夜里') ||
                          normalized.contains('今晚') ||
                          normalized.contains('今夜') ||
                          normalized.contains('明晚'))
                      ? '晚上'
                      : normalized.contains('上午')
                          ? '上午'
                          : normalized.contains('中午')
                              ? '中午'
                              : '');
          setState(() {
            if (_draftDayPrefix.isNotEmpty && _draftTimePrefix.isNotEmpty) {
              prompt = '$_draftDayPrefix$_draftTimePrefix几点提醒您？';
            } else if (_draftDayPrefix.isNotEmpty) {
              prompt = '$_draftDayPrefix几点提醒您？';
            } else if (_draftTimePrefix.isNotEmpty) {
              prompt = '今天$_draftTimePrefix几点提醒您？';
            } else {
              prompt = '几点提醒您？';
            }
          });
          return;
        }
        _draftReminderContent = null;
        _draftDayPrefix = '';
        _draftTimePrefix = '';
        await _createReminder(result);
        return;

      case AppIntent.createMedication:
        if (result.missingField == 'time') {
          setState(() => prompt =
              '每天几点提醒您服用${result.content ?? '药物'}？请把完整安排再说一次，例如“每天晚上八点提醒我吃降压药”。');
          return;
        }
        await _createMedication(result);
        return;

      case AppIntent.queryToday:
        final reminders = await widget.database.getTodayReminders();
        if (!mounted) return;
        final pendingItems =
            reminders.where((r) => r.status == ReminderStatus.pending).toList();
        setState(() {
          prompt = pendingItems.isEmpty
              ? '今天没有待完成的提醒。'
              : '今天还有${pendingItems.length}件事：\n${pendingItems.map((r) => '${DateFormat('HH:mm').format(r.scheduledAt)} ${r.content}').join('\n')}';
        });
        return;

      case AppIntent.saveObject:
        await _saveObject(result);
        return;

      case AppIntent.clearAllData:
        setState(() {
          pending = result;
          prompt = '确定要清除本机全部数据吗？请说“确认”，或点击“对”。';
        });
        return;

      case AppIntent.queryObject:
        final memory = await widget.database.findObject(result.objectName!);
        if (!mounted) return;
        setState(
          () => prompt = memory == null
              ? '我没有找到${result.objectName}的位置记录。'
              : '我记得：${memory.objectName}在${memory.locationText}。',
        );
        return;

      case AppIntent.medicalRisk:
        setState(() => prompt = '我不能替医生判断或修改用药方案。涉及剂量、停药、换药或补服，请咨询医生或相关专业人员。');
        return;

      case AppIntent.unknown:
        setState(() => prompt = '这句话我还没听懂。您可以说“下午四点提醒我收衣服”，或者“帮我记住钥匙放在玄关抽屉里”。');
        return;
    }
  }

  Future<void> _saveObject(ParsedIntent action) async {
    if (action.objectName == null || action.location == null) return;
    final now = DateTime.now();
    await widget.database.upsertObjectMemory(
      ObjectMemory(
        id: _uuid.v4(),
        objectName: action.objectName!,
        locationText: action.location!,
        createdAt: now,
        updatedAt: now,
      ),
    );
    unawaited(
      _familySync.syncLocalData(widget.database).catchError((_) => false),
    );
    if (!mounted) return;
    setState(() {
      pending = null;
      prompt = '✓ 已经记住了\n${action.objectName}在${action.location}。';
    });
  }

  Future<void> _createReminder(ParsedIntent action) async {
    if (action.scheduledAt == null || action.content == null) return;
    setState(() => busy = true);
    final result = await _reminders.create(
      content: action.content!,
      scheduledAt: action.scheduledAt!,
      idempotencyKey:
          '${action.content}-${action.scheduledAt!.toIso8601String()}',
    );
    if (result.isSuccess) {
      unawaited(
        _familySync.syncLocalData(widget.database).catchError((_) => false),
      );
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      pending = null;
      prompt = result.isSuccess
          ? '✓ 已经设置好了\n${DateFormat('M月d日 HH:mm').format(action.scheduledAt!)}\n${action.content}'
          : '这次没有设置成功：${result.error}';
    });
  }

  Future<void> _createMedication(ParsedIntent action) async {
    if (action.scheduledAt == null || action.content == null) return;
    setState(() => busy = true);
    final time = action.scheduledAt!;
    final result = await _medications.create(
      displayName: action.content!,
      timeMinutes: time.hour * 60 + time.minute,
    );
    if (result.isSuccess) {
      unawaited(
          _familySync.syncLocalData(widget.database).catchError((_) => false));
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      prompt = result.isSuccess
          ? '✓ 每日用药提醒已设置\n每天 ${DateFormat('HH:mm').format(time)}\n${action.content}'
          : '这次没有设置成功：${result.error}';
    });
  }

  Future<void> _confirm() async {
    final action = pending;
    if (action == null) return;

    if (action.intent == AppIntent.createReminder) {
      await _createReminder(action);
      return;
    }

    if (action.intent == AppIntent.saveObject) {
      await _saveObject(action);
      return;
    }

    if (action.intent == AppIntent.clearAllData) {
      await clearAllLocalData(widget.database, widget.notifications);
      if (!mounted) return;
      setState(() {
        pending = null;
        prompt = '本机数据、提醒和家属配对已清除。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('和我说'),
        actions: [
          if (isSupabaseEdgeAiBuild)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: Chip(
                  avatar: Icon(Icons.cloud_done_outlined, size: 18),
                  label: Text('Edge AI 版'),
                ),
              ),
            )
          else if (isDirectGlmTestBuild)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: Chip(
                  avatar: Icon(Icons.warning_amber_rounded, size: 18),
                  label: Text('直连测试版'),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 190),
                        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFDFBF6), AppTheme.softGreen],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(27),
                          border: Border.all(color: AppTheme.divider),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: busy
                              ? const Column(
                                  key: ValueKey('assistant-busy'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 4,
                                      ),
                                    ),
                                    SizedBox(height: 18),
                                    Text(
                                      '正在理解您的话……',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 7),
                                    Text(
                                      '请稍等一会儿',
                                      style: TextStyle(fontSize: 18),
                                    ),
                                  ],
                                )
                              : Column(
                                  key: const ValueKey('assistant-prompt'),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.chat_bubble_rounded,
                                      color: AppTheme.primary,
                                      size: 36,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      prompt,
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(height: 1.45),
                                    ),
                                    if (prompt == '今天想让我记什么？') ...[
                                      const SizedBox(height: 10),
                                      const Text(
                                        '比如：两分钟后提醒我喝水',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppTheme.textSecondary,
                                          fontSize: 18,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    OutlinedButton.icon(
                                      onPressed: () => _speech.speak(prompt),
                                      icon: const Icon(
                                        Icons.volume_up_outlined,
                                        size: 25,
                                      ),
                                      label: const Text('读给我听'),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: (_lastSource == ParseSource.ai
                                    ? AppTheme.primary
                                    : _lastSource == ParseSource.fallback
                                        ? AppTheme.warning
                                        : AppTheme.textSecondary)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _lastSource == ParseSource.ai
                                    ? Icons.auto_awesome_rounded
                                    : _lastSource == ParseSource.fallback
                                        ? Icons.cloud_off_rounded
                                        : Icons.bolt_rounded,
                                size: 19,
                                color: _lastSource == ParseSource.ai
                                    ? AppTheme.primary
                                    : _lastSource == ParseSource.fallback
                                        ? AppTheme.warning
                                        : AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                parseStatus.isEmpty
                                    ? _configuredStatus
                                    : parseStatus,
                                style: TextStyle(
                                  color: _lastSource == ParseSource.ai
                                      ? AppTheme.primary
                                      : _lastSource == ParseSource.fallback
                                          ? AppTheme.warning
                                          : AppTheme.textSecondary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Semantics(
                        button: true,
                        label: listening ? '结束语音输入' : '开始语音输入',
                        child: GestureDetector(
                          onTap: busy ? null : _toggleListening,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: listening ? 126 : 112,
                            height: listening ? 126 : 112,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: listening
                                  ? AppTheme.warning.withValues(alpha: 0.15)
                                  : AppTheme.softGreen,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: listening
                                    ? AppTheme.warning
                                    : const Color(0xFFBFD4C6),
                                width: 2,
                              ),
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: listening
                                    ? AppTheme.warning
                                    : AppTheme.primary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (listening
                                            ? AppTheme.warning
                                            : AppTheme.primary)
                                        .withValues(alpha: 0.28),
                                    blurRadius: 18,
                                    offset: const Offset(0, 7),
                                  ),
                                ],
                              ),
                              child: Icon(
                                listening
                                    ? Icons.stop_rounded
                                    : Icons.mic_rounded,
                                color: Colors.white,
                                size: 50,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        listening ? '正在聆听，点一下结束' : '点一下开始说话',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              if (pending != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy ? null : _confirm,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('对'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  pending = null;
                                  prompt = '好的，哪里不对？请重新告诉我。';
                                }),
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('不对'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 19),
                      textInputAction: TextInputAction.send,
                      decoration: const InputDecoration(
                        hintText: '也可以在这里输入文字',
                        prefixIcon: Icon(Icons.edit_outlined, size: 25),
                      ),
                      onSubmitted: busy
                          ? null
                          : (text) {
                              final value = text.trim();
                              if (value.isNotEmpty) _handle(value);
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 62,
                    child: FilledButton(
                      onPressed: busy
                          ? null
                          : () {
                              final text = _controller.text.trim();
                              if (text.isNotEmpty) _handle(text);
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(72, 62),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: const Text('发送'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
