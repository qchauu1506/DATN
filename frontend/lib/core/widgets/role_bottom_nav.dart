
import 'package:flutter/material.dart';

class RoleTab {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const RoleTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

class RoleBottomNav extends StatelessWidget {
  final int index;
  final Color color;
  final List<RoleTab> tabs;
  final ValueChanged<int> onSelected;

  const RoleBottomNav({
    super.key,
    required this.index,
    required this.color,
    required this.tabs,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE8EEF5),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          height: 72,
          backgroundColor: Colors.white,
          elevation: 0,
          selectedIndex: index,
          indicatorColor: color.withValues(alpha: 0.12),
          labelBehavior:
              NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: onSelected,
          destinations: tabs.map((tab) {
            return NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(
                tab.selectedIcon,
                color: color,
              ),
              label: tab.label,
            );
          }).toList(),
        ),
      ),
    );
  }
}
