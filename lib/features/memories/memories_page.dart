import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';
import '../../core/speech/speech_service.dart';
import '../../core/theme/app_theme.dart';

class MemoriesPage extends StatefulWidget {
  const MemoriesPage({
    super.key,
    required this.database,
    this.refreshToken = 0,
  });

  final DatabaseService database;
  final int refreshToken;

  @override
  State<MemoriesPage> createState() => _MemoriesPageState();
}

class _MemoriesPageState extends State<MemoriesPage> {
  late Future<List<ObjectMemory>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MemoriesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  void _load() => _future = widget.database.listObjectMemories();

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
                  Icons.menu_book_rounded,
                  color: AppTheme.primary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '我的生活记忆',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    Text(
                      '东西放在哪里',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          FutureBuilder<List<ObjectMemory>>(
            future: _future,
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <ObjectMemory>[];
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (items.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          color: AppTheme.primary,
                          size: 48,
                        ),
                        SizedBox(height: 14),
                        Text(
                          '还没有保存物品位置',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          '可以在首页说：\n“帮我记住钥匙放在玄关抽屉里。”',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final memory in items) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(19),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 58,
                                  height: 58,
                                  decoration: const BoxDecoration(
                                    color: AppTheme.softGreen,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.inventory_2_outlined,
                                    color: AppTheme.primary,
                                    size: 31,
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        memory.objectName,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 7),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Padding(
                                            padding: EdgeInsets.only(top: 2),
                                            child: Icon(
                                              Icons.place_outlined,
                                              color: AppTheme.textSecondary,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              memory.locationText,
                                              style: const TextStyle(
                                                color: AppTheme.textSecondary,
                                                fontSize: 19,
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Divider(height: 1),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        SpeechService.instance.speak(
                                      '${memory.objectName}在${memory.locationText}',
                                    ),
                                    icon: const Icon(
                                      Icons.volume_up_outlined,
                                      size: 25,
                                    ),
                                    label: const Text('朗读位置'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                IconButton.outlined(
                                  tooltip: '删除位置记录',
                                  icon: const Icon(Icons.delete_outline),
                                  color: AppTheme.warning,
                                  iconSize: 27,
                                  constraints: const BoxConstraints(
                                    minWidth: 58,
                                    minHeight: 58,
                                  ),
                                  onPressed: () async {
                                    await widget.database.deleteObject(
                                      memory.id,
                                    );
                                    setState(_load);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
