import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/igris_app_state.dart';
import '../theme/app_theme.dart';
import 'assistant_screen.dart';
import 'drawer_page.dart';
import 'today_screen.dart';

class IgrisShell extends StatelessWidget {
  const IgrisShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IgrisAppState>();
    const todayScreen = TodayScreen();
    const queueScreen = DrawerPage();
    const assistantScreen = AssistantScreen();

    final screens = [
      todayScreen,
      queueScreen,
      assistantScreen,
    ];

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.4,
            colors: [
              Color(0x221B2C5F),
              AppTheme.background,
              AppTheme.background,
            ],
          ),
        ),
        child: SafeArea(
          child: screens[state.selectedTabIndex.clamp(0, screens.length - 1)],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          height: 84,
          decoration: BoxDecoration(
            color: AppTheme.panel.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 28,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.today_outlined,
                label: 'Today',
                selected: state.selectedTabIndex == 0,
                onTap: () => context.read<IgrisAppState>().selectTab(0),
              ),
              _NavItem(
                icon: Icons.inventory_2_outlined,
                label: 'Queue',
                selected: state.selectedTabIndex == 1,
                onTap: () => context.read<IgrisAppState>().selectTab(1),
              ),
              _NavItem(
                icon: Icons.auto_awesome_outlined,
                label: 'Assistant',
                selected: state.selectedTabIndex == 2,
                onTap: () => context.read<IgrisAppState>().selectTab(2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected
              ? AppTheme.neonPurple.withValues(alpha: 0.12)
              : Colors.transparent,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? AppTheme.electricViolet : AppTheme.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppTheme.textPrimary : AppTheme.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
