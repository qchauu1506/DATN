import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/widgets/role_bottom_nav.dart';
import '../../auth/data/auth_api.dart';
import 'dashboard/admin_dashboard_panel.dart';
import 'users/admin_users_panel.dart';
import 'moderation/admin_moderation_panel.dart';
import 'reports/admin_reports_panel.dart';

class AdminHomeScreen extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLogout;

  const AdminHomeScreen({
    super.key,
    required this.session,
    required this.onLogout,
  });

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _index = 0;

  static const _tabs = [
    RoleTab(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    RoleTab(
      label: 'Tài khoản',
      icon: Icons.manage_accounts_outlined,
      selectedIcon: Icons.manage_accounts_rounded,
    ),
    RoleTab(
      label: 'Kiểm duyệt',
      icon: Icons.shield_outlined,
      selectedIcon: Icons.shield_rounded,
    ),
    RoleTab(
      label: 'Báo cáo',
      icon: Icons.flag_outlined,
      selectedIcon: Icons.flag_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: RoleBottomNav(
        index: _index,
        color: AppColors.purple,
        tabs: _tabs,
        onSelected: (value) {
          setState(() => _index = value);
        },
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          child: KeyedSubtree(key: ValueKey(_index), child: _page()),
        ),
      ),
    );
  }

  Widget _page() {
    switch (_index) {
      case 0:
        return _dashboard();
      case 1:
        return AdminUsersPanel(accessToken: widget.session.accessToken);

      case 2:
        return AdminModerationPanel(accessToken: widget.session.accessToken);

      default:
        return AdminReportsPanel(accessToken: widget.session.accessToken);
    }
  }

  Widget _dashboard() {
    return Column(
      children: [
        // Giữ lại tiêu đề tài khoản Admin và nút đăng xuất.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: RoleHeader(
                title: 'Admin Center',
                subtitle: widget.session.email,
                accent: AppColors.purple,
                onLogout: widget.onLogout,
              ),
            ),
          ),
        ),

        // Giữ các lối tắt từ Dashboard cũ.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _quickAction(Icons.groups_rounded, 'Người dùng', 1),
                    const SizedBox(width: 8),
                    _quickAction(Icons.apartment_rounded, 'Công ty và tin', 2),
                    const SizedBox(width: 8),
                    _quickAction(Icons.flag_rounded, 'Báo cáo', 3),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Panel thống kê tự dùng ListView: cần Expanded để có chiều cao
        // hữu hạn, không bọc bên ngoài bằng SingleChildScrollView.
        Expanded(
          child: AdminDashboardPanel(
            accessToken: widget.session.accessToken,
            dashboardPath: '/api/admin/dashboard',
          ),
        ),
      ],
    );
  }

  Widget _quickAction(IconData icon, String title, int tab) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppColors.purple),
      label: Text(title),
      onPressed: () => setState(() => _index = tab),
    );
  }
}
