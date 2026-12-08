import 'package:flutter/material.dart';

import '../domain/dates.dart';
import 'chart_screen.dart';
import 'collect_screen.dart';
import 'members_screen.dart';
import 'payout_screen.dart';
import 'scope.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({this.today, super.key});

  final DateTime? today;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  static const _titles = ['Collect', 'Members', 'Payout', 'Rate chart'];

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final today = dayOf(widget.today ?? DateTime.now());
    final name = store.book.centreName;
    final warning = !store.isPersistent
        ? 'This device gave the app no storage: nothing will be kept.'
        : store.saveError;

    return Scaffold(
      appBar: AppBar(
        title: Text(name.isEmpty ? _titles[_tab] : '${_titles[_tab]} · $name'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (warning != null)
            MaterialBanner(
              content: Text(warning),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(
            child: switch (_tab) {
              0 => CollectScreen(today: today),
              1 => MembersScreen(today: today),
              2 => PayoutScreen(today: today),
              _ => const ChartScreen(),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.water_drop_outlined),
            label: 'Collect',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Members',
          ),
          NavigationDestination(
            icon: Icon(Icons.payments_outlined),
            label: 'Payout',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_on_outlined),
            label: 'Rate chart',
          ),
        ],
      ),
    );
  }
}
