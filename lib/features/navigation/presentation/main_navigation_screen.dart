import 'package:flutter/material.dart';

import '../../home/presentation/home_screen.dart';
import '../../sets/presentation/sets_screen.dart';
import '../../stats/presentation/stats_screen.dart';

/// Główny ekran z dolnym paskiem nawigacyjnym (NavigationBar MD3).
///
/// Zarządza 3 głównymi zakładkami aplikacji:
/// 1. Start (HomeScreen)
/// 2. Zestawy (SetsScreen)
/// 3. Statystyki (StatsScreen)
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({
    super.key,
    this.initialIndex = 0,
  });

  final int initialIndex;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _onDestinationSelected(int index) {
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(
            onNavigateToSets: () => _onDestinationSelected(1),
          ),
          const SetsScreen(),
          const StatsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Start',
            tooltip: 'Ekran główny',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style_rounded),
            label: 'Zestawy',
            tooltip: 'Wszystkie zestawy',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Statystyki',
            tooltip: 'Statystyki nauki',
          ),
        ],
      ),
    );
  }
}

