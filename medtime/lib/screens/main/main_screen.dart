import 'package:flutter/material.dart';
import 'package:medtime/screens/account/profile_screen.dart';
import 'package:medtime/schedule/schedule_screen.dart';
import 'navbar.dart';
import '../../home/home_screen.dart';
import '../drug/drug_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentNavIndex = 0;

  List<Widget> get _screens => [
    HomeScreen(
      onNavigateToDrugs: () {
        setState(() {
          _currentNavIndex = 1;
        });
      },
    ),
    const DrugScreen(),
    const ScheduleScreen(),
    const AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentNavIndex, children: _screens),
      bottomNavigationBar: Navbar(
        selectedIndex: _currentNavIndex,
        onItemTapped: (index) {
          setState(() {
            _currentNavIndex = index;
          });
        },
      ),
    );
  }
}