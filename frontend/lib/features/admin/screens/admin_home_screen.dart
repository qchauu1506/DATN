import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/config/salio_assets.dart';
import '../../../core/widgets/role_bottom_nav.dart';
import '../../../core/widgets/role_top_nav.dart';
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
    RoleTab(label: 'Dashboard', icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard_rounded),
    RoleTab(label: 'Tài khoản', icon: Icons.manage_accounts_outlined, selectedIcon: Icons.manage_accounts_rounded),
    RoleTab(label: 'Kiểm duyệt', icon: Icons.shield_outlined, selectedIcon: Icons.shield_rounded),
    RoleTab(label: 'Báo cáo', icon: Icons.flag_outlined, selectedIcon: Icons.flag_rounded),
  ];

  void _selectTab(int value) => setState(() => _index = value);

  @override
  Widget build(BuildContext context) {
    final wideNav = RoleTopNav.useTopNav(context);
    return Scaffold(
      appBar: wideNav ? RoleTopNav(
        index: _index,
        color: AppColors.purple,
        tabs: _tabs,
        onSelected: _selectTab,
        roleLabel: 'Quản trị viên',
        accountName: widget.session.email,
        onLogout: widget.onLogout,
      ) : null,
      bottomNavigationBar: wideNav ? null : RoleBottomNav(
        index: _index,
        color: AppColors.purple,
        tabs: _tabs,
        onSelected: _selectTab,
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
    return AdminDashboardPanel(
      accessToken: widget.session.accessToken,
      dashboardPath: '/api/admin/dashboard',
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _desktopHeading(),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _quickAction(Icons.groups_rounded, 'Người dùng', 1),
            _quickAction(Icons.apartment_rounded, 'Công ty và tin', 2),
            _quickAction(Icons.flag_rounded, 'Báo cáo', 3),
          ]),
        ],
      ),
    );
  }

  Widget _desktopHeading() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
      decoration: BoxDecoration(
        color: AppColors.purple,
        image: DecorationImage(image: const AssetImage(SalioAssets.admin), fit: BoxFit.cover, colorFilter: ColorFilter.mode(AppColors.navy.withValues(alpha: .72), BlendMode.srcOver), onError: (_, __) {}),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(children: [
        const Icon(Icons.admin_panel_settings_outlined, color: Colors.white, size: 42),
        const SizedBox(width: 15),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Admin Center', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(widget.session.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 5),
          const Text('Theo dõi hoạt động, tài khoản và chất lượng tuyển dụng trên Salio.', style: TextStyle(color: Colors.white70, fontSize: 12)),
        ])),
        if (!RoleTopNav.useTopNav(context)) IconButton(tooltip: 'Đăng xuất', onPressed: widget.onLogout, icon: const Icon(Icons.logout_rounded, color: Colors.white)),
      ]),
    );
  }

  Widget _quickAction(IconData icon, String title, int tab) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppColors.purple),
      label: Text(title),
      onPressed: () => _selectTab(tab),
    );
  }
}
