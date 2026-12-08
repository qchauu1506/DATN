import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../config/salio_assets.dart';
import 'role_bottom_nav.dart';

/// Shared top navigation for wide screens. Mobile keeps RoleBottomNav.
class RoleTopNav extends StatelessWidget implements PreferredSizeWidget {
  static const double breakpoint = 900;
  static bool useTopNav(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= breakpoint;

  final int index;
  final Color color;
  final List<RoleTab> tabs;
  final ValueChanged<int> onSelected;
  final String roleLabel;
  final String accountName;
  final VoidCallback onLogout;
  final Widget? avatar;
  final List<Widget> actions;

  const RoleTopNav({
    super.key,
    required this.index,
    required this.color,
    required this.tabs,
    required this.onSelected,
    required this.roleLabel,
    required this.accountName,
    required this.onLogout,
    this.avatar,
    this.actions = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: AppColors.navy.withValues(alpha: .12),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelected(0),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          SalioAssets.logo, width: 40, height: 40,
                          fit: BoxFit.cover, alignment: Alignment.center,
                          errorBuilder: (_, __, ___) => Icon(Icons.work_outline_rounded, color: color),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Salio', style: TextStyle(color: AppColors.navy, fontSize: 22, fontWeight: FontWeight.w800)),
                          Text(roleLabel, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < tabs.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: _TopNavItem(
                                tab: tabs[i],
                                selected: i == index,
                                color: color,
                                onTap: () => onSelected(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ...actions,
                PopupMenuButton<String>(
                  tooltip: 'Tài khoản',
                  onSelected: (value) {
                    if (value == 'logout') onLogout();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Text(accountName.isEmpty ? roleLabel : accountName, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'logout',
                      child: Row(children: [Icon(Icons.logout_rounded), SizedBox(width: 10), Text('Đăng xuất')]),
                    ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        avatar ?? CircleAvatar(
                          radius: 18,
                          backgroundColor: color.withValues(alpha: .12),
                          child: Icon(Icons.person_outline_rounded, color: color),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopNavItem extends StatefulWidget {
  final RoleTab tab;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _TopNavItem({required this.tab, required this.selected, required this.color, required this.onTap});

  @override
  State<_TopNavItem> createState() => _TopNavItemState();
}

class _TopNavItemState extends State<_TopNavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected || _hover;
    final foreground = active ? widget.color : AppColors.muted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Semantics(
        selected: widget.selected,
        button: true,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 7),
            decoration: BoxDecoration(
              color: active ? widget.color.withValues(alpha: .08) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(widget.selected ? widget.tab.selectedIcon : widget.tab.icon, size: 19, color: foreground),
                  const SizedBox(width: 6),
                  Text(widget.tab.label, style: TextStyle(color: foreground, fontSize: 13, fontWeight: widget.selected ? FontWeight.w800 : FontWeight.w600)),
                ]),
                const SizedBox(height: 7),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 3,
                  width: widget.selected ? 38 : 0,
                  decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(8)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
