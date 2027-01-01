
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/account_avatar.dart';
import '../../../../core/widgets/salio_banner.dart';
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
  State<CandidateProfileScreen> createState() =>
      _CandidateProfileScreenState();
}

class _CandidateProfileScreenState
    extends State<CandidateProfileScreen> {
  late int _section;

  static const _navy = Color(0xFF243B53);
  static const _blue = Color(0xFF426B9C);
  static const _lightBlue = Color(0xFFE5EDF7);
  static const _muted = Color(0xFF64788F);

  @override
  void initState() {
    super.initState();
    _section = widget.startWithCvs ? 1 : 0;
  }

  @override
  void didUpdateWidget(
    covariant CandidateProfileScreen oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (widget.startWithCvs && !oldWidget.startWithCvs) {
      _section = 1;
    }
  }

  Widget _choice(int index, String label, IconData icon) {
    final selected = _section == index;

    return TextButton.icon(
      onPressed: () => setState(() => _section = index),
      icon: Icon(icon, size: 21),
      label: Text(label),
      style: TextButton.styleFrom(
        backgroundColor:
            selected ? _lightBlue : Colors.transparent,
        foregroundColor: selected ? _blue : _muted,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
        ),
        textStyle: TextStyle(
          fontSize: 16,
          fontWeight: selected
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    );
  }

  Widget _selectedPanel() {
    switch (_section) {
      case 1:
        return CvManagerScreen(
          key: const ValueKey('cvs'),
          accessToken: widget.session.accessToken,
        );

      case 2:
        return CandidateMyReportsPanel(
          key: const ValueKey('reports'),
          accessToken: widget.session.accessToken,
        );

      default:
        return _accountInfo();
    }
  }

  Widget _profileHeader() {
    final name = widget.session.fullName.isEmpty
        ? 'Ứng viên Salio'
        : widget.session.fullName;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 30 : 18,
                  vertical: wide ? 28 : 22,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFE3ECF8),
                      Color(0xFFF0F5FA),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: AccountAvatar(
                        accessToken: widget.session.accessToken,
                        fullName: name,
                        radius: wide ? 43 : 32,
                      ),
                    ),
                    SizedBox(width: wide ? 24 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TÀI KHOẢN CÁ NHÂN',
                            style: TextStyle(
                              color: _blue,
                              fontSize: 13,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            name,
                            style: TextStyle(
                              color: _navy,
                              fontSize: wide ? 30 : 24,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.session.email,
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Row(
                            children: [
                              Icon(
                                Icons.camera_alt_outlined,
                                color: _blue,
                                size: 17,
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Nhấn vào ảnh để thay avatar',
                                  style: TextStyle(
                                    color: _blue,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(
                height: 1,
                color: AppColors.border,
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 20 : 12,
                  vertical: 10,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _choice(
                      0,
                      'Thông tin',
                      Icons.person_outline_rounded,
                    ),
                    _choice(
                      1,
                      'CV của tôi',
                      Icons.description_outlined,
                    ),
                    _choice(
                      2,
                      'Báo cáo của tôi',
                      Icons.flag_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _accountInfo() {
    return ProfessionalProfilePanel(
      key: const ValueKey('professional'),
      accessToken: widget.session.accessToken,
      fullName: widget.session.fullName,
      email: widget.session.email,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SalioContent(
        maxWidth: 1160,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _profileHeader(),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 270),
              child: _selectedPanel(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
