import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/database/database_service.dart';
import '../../core/notification/notification_service.dart';
import '../../core/sync/supabase_family_service.dart';
import '../memories/memories_page.dart';
import '../reminders/reminders_page.dart';
import '../settings/settings_page.dart';
import 'home_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.database,
    required this.notifications,
  });

  final DatabaseService database;
  final NotificationService notifications;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int index = 0;
  int _remindersRefreshToken = 0;
  int _memoriesRefreshToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_pullFamilyData());
    }
  }

  Future<void> _pullFamilyData() async {
    try {
      final pulled = await SupabaseFamilyService.instance.pullRemoteData(
        widget.database,
        widget.notifications,
      );
      if (!pulled || !mounted) return;
      setState(() {
        _remindersRefreshToken++;
        _memoriesRefreshToken++;
      });
    } catch (_) {
      // Cloud sync is best effort; local data remains available offline.
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(database: widget.database, notifications: widget.notifications),
      RemindersPage(
        database: widget.database,
        notifications: widget.notifications,
        refreshToken: _remindersRefreshToken,
      ),
      MemoriesPage(
        database: widget.database,
        refreshToken: _memoriesRefreshToken,
      ),
      SettingsPage(
        database: widget.database,
        notifications: widget.notifications,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) {
          setState(() {
            index = value;
            if (value == 0) {
              unawaited(_pullFamilyData());
            }
            if (value == 1) {
              _remindersRefreshToken++;
            }
            if (value == 2) {
              _memoriesRefreshToken++;
            }
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '首页',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: '提醒',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark),
            label: '记忆',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
