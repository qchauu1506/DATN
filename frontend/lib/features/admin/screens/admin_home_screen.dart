import 'package:flutter/material.dart';
import '../../../core/widgets/salio_about_screen.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/config/salio_assets.dart';
import '../../../core/widgets/role_bottom_nav.dart';
import '../../../core/widgets/role_top_nav.dart';
import '../../../core/widgets/salio_banner.dart';
import '../../auth/data/auth_api.dart';
import 'dashboard/admin_dashboard_panel.dart';
import 'users/admin_users_panel.dart';
import 'moderation/admin_moderation_panel.dart';
import 'reports/admin_reports_panel.dart';

class AdminHomeScreen extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLogout;
  const AdminHomeScreen({super.key, required this.session, required this.onLogout});
  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _index = 0;
  final _navigator = GlobalKey<NavigatorState>();
  static const _tabs = [
    RoleTab(label: 'Dashboard', icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard_rounded),
    RoleTab(label: 'Tài khoản', icon: Icons.manage_accounts_outlined, selectedIcon: Icons.manage_accounts_rounded),
    RoleTab(label: 'Kiểm duyệt', icon: Icons.shield_outlined, selectedIcon: Icons.shield_rounded),
    RoleTab(label: 'Báo cáo', icon: Icons.flag_outlined, selectedIcon: Icons.flag_rounded),
    RoleTab(label: 'Về Salio', icon: Icons.info_outline_rounded, selectedIcon: Icons.info_rounded),
  ];
  void _selectTab(int value) {
    _navigator.currentState?.popUntil((route) => route.isFirst);
    if (_index != value) setState(() => _index = value);
  }
  @override
  Widget build(BuildContext context) {
    final wide = RoleTopNav.useTopNav(context);
    return Scaffold(
      appBar: wide ? RoleTopNav(index: _index, color: AppColors.purple, tabs: _tabs,
        onSelected: _selectTab, roleLabel: 'Quản trị viên', accountName: widget.session.email,
        onLogout: widget.onLogout) : null,
      bottomNavigationBar: wide ? null : SalioAboutBottomNav(index: _index, color: AppColors.purple,
        tabs: _tabs, onSelected: _selectTab),
      body: SafeArea(child: NavigatorPopHandler<Object?>(
        onPopWithResult: (result) {
          final nav = _navigator.currentState;
          if (nav != null && nav.canPop()) nav.pop(result);
        },
        child: Navigator(key: _navigator, onDidRemovePage: (_) {}, pages: [
          MaterialPage<Object?>(key: const ValueKey('admin-root'), child: Builder(builder: (_) =>
            KeyedSubtree(key: ValueKey(_index), child: _page()))),
        ]),
      )),
    );
  }
  Widget _page() => switch (_index) {
    0 => _dashboard(),
    1 => AdminUsersPanel(accessToken: widget.session.accessToken),
    2 => AdminModerationPanel(accessToken: widget.session.accessToken),
    3 => AdminReportsPanel(accessToken: widget.session.accessToken),
    4 => SalioAboutScreen(
      role: SalioAboutRole.admin,
      onPrimary: () => _selectTab(0),
      onSecondary: () => _selectTab(3),
    ),
    _ => _dashboard(),
  };
  Widget _dashboard() => AdminDashboardPanel(
    accessToken: widget.session.accessToken, dashboardPath: '/api/admin/dashboard',
    header: SalioBanner(pastel: true, mobileMinHeight: 145, imagePath: SalioAssets.admin,
      eyebrow: 'SALIO  /  QUẢN TRỊ HỆ THỐNG', title: 'Admin Center',
      subtitle: 'Theo dõi hoạt động, tài khoản và chất lượng tuyển dụng trên Salio.',
      actions: [Text(widget.session.email, style: const TextStyle(color: Color(0xFF55469A), fontWeight: FontWeight.w600)),
        if (!RoleTopNav.useTopNav(context)) OutlinedButton.icon(onPressed: widget.onLogout, icon: const Icon(Icons.logout_rounded), label: const Text('Đăng xuất'))]),
    headerActions: Wrap(spacing: 8, runSpacing: 8, children: [
      _quickAction(Icons.groups_rounded, 'Người dùng', 1),
      _quickAction(Icons.apartment_rounded, 'Công ty và tin', 2),
      _quickAction(Icons.flag_rounded, 'Báo cáo', 3),
    ]),
  );
  Widget _quickAction(IconData icon, String title, int tab) => ActionChip(
    avatar: Icon(icon, size: 18, color: AppColors.purple), label: Text(title),
    onPressed: () => _selectTab(tab));
}
