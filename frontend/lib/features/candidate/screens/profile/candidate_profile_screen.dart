import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/account_avatar.dart';
import '../../../auth/data/auth_api.dart';
import 'professional_profile_panel.dart';
import 'cv_manager_screen.dart';
import 'candidate_my_reports_panel.dart';

class CandidateProfileScreen extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLogout;
  final bool startWithCvs;

  const CandidateProfileScreen({
    super.key,
    required this.session,
    required this.onLogout,
    this.startWithCvs = false,
  });

  @override
  State<CandidateProfileScreen> createState() => _CandidateProfileScreenState();
}

class _CandidateProfileScreenState extends State<CandidateProfileScreen> {
  late int _section;

  @override
  void initState() {
    super.initState();
    _section = widget.startWithCvs ? 1 : 0;
  }

  @override
  void didUpdateWidget(covariant CandidateProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startWithCvs && !oldWidget.startWithCvs) _section = 1;
  }

  Widget _choice(int index, String label, IconData icon) => ChoiceChip(
    avatar: Icon(icon, size: 18),
    label: Text(label),
    selected: _section == index,
    onSelected: (_) => setState(() => _section = index),
  );

  Widget _selectedPanel() {
    switch (_section) {
      case 1:
        return CvManagerScreen(key: const ValueKey('cvs'), accessToken: widget.session.accessToken);
      case 2:
        return CandidateMyReportsPanel(key: const ValueKey('reports'), accessToken: widget.session.accessToken);
      default:
        return _accountInfo();
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 930),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RoleHeader(title: 'Không gian cá nhân', subtitle: 'Hồ sơ và tài liệu ứng tuyển', accent: AppColors.blue, onLogout: widget.onLogout),
        const SizedBox(height: 23),
        _profileHeader(),
        const SizedBox(height: 24),
        Wrap(spacing: 10, runSpacing: 10, children: [
          _choice(0, 'Thông tin', Icons.person_outline_rounded),
          _choice(1, 'CV của tôi', Icons.description_outlined),
          _choice(2, 'Báo cáo của tôi', Icons.flag_outlined),
        ]),
        const SizedBox(height: 22),
        AnimatedSwitcher(duration: const Duration(milliseconds: 270), child: _selectedPanel()),
        const SizedBox(height: 35),
      ]),
    )),
  );

  Widget _profileHeader() {
    final name = widget.session.fullName.isEmpty ? 'Ứng viên Salio' : widget.session.fullName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFE4F1FF), Color(0xFFF1F8FF)]),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        AccountAvatar(accessToken: widget.session.accessToken, fullName: name, radius: 43),
        const SizedBox(width: 20),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('HỒ SƠ ỨNG VIÊN', style: TextStyle(color: AppColors.blueDark, fontSize: 11, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.navy, fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(widget.session.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 8),
          const Text('Nhấn vào ảnh để thay avatar', style: TextStyle(color: AppColors.blue, fontSize: 11, fontWeight: FontWeight.w500)),
        ])),
      ]),
    );
  }

  Widget _accountInfo() => ProfessionalProfilePanel(
    key: const ValueKey('professional'),
    accessToken: widget.session.accessToken,
    fullName: widget.session.fullName,
    email: widget.session.email,
  );
}
