import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/database/models.dart';

class MedicationsPage extends StatefulWidget {
  const MedicationsPage({super.key, required this.database});
  final DatabaseService database;

  @override
  State<MedicationsPage> createState() => _MedicationsPageState();
}

class _MedicationsPageState extends State<MedicationsPage> {
  late Future<List<MedicationRecord>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _future = widget.database.listMedications();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('生活用药记录')),
      body: FutureBuilder<List<MedicationRecord>>(
        future: _future,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <MedicationRecord>[];
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('还没有生活用药记录。\n这里只记录已经确定的安排，不提供医疗判断。', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, height: 1.5)),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, index) {
              final item = items[index];
              return Card(
                child: ListTile(
                  minVerticalPadding: 18,
                  title: Text(item.displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  subtitle: Text('${item.scheduleText}\n暂无完成确认', style: const TextStyle(fontSize: 18, height: 1.5)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
