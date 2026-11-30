import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/account_avatar.dart';

import '../../../auth/data/auth_api.dart';

import 'professional_profile_panel.dart';
import 'cv_manager_screen.dart';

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
  late bool _showCvs;

  @override
  void initState() {
    super.initState();
    _showCvs = widget.startWithCvs;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 930,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RoleHeader(
                title: 'Không gian cá nhân',
                subtitle: 'Hồ sơ và tài liệu ứng tuyển',
                accent: AppColors.blue,
                onLogout: widget.onLogout,
              ),

              const SizedBox(height: 23),

              // Khung thông tin cá nhân và avatar
              _profileHeader(),

              const SizedBox(height: 24),

              // Chuyển đổi giữa hồ sơ và CV
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ChoiceChip(
                    avatar: const Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                    ),
                    label: const Text('Thông tin'),
                    selected: !_showCvs,
                    onSelected: (_) {
                      setState(() => _showCvs = false);
                    },
                  ),

                  ChoiceChip(
                    avatar: const Icon(
                      Icons.description_outlined,
                      size: 18,
                    ),
                    label: const Text('CV của tôi'),
                    selected: _showCvs,
                    onSelected: (_) {
                      setState(() => _showCvs = true);
                    },
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // Nội dung từng mục
              AnimatedSwitcher(
                duration: const Duration(
                  milliseconds: 270,
                ),
                child: _showCvs
                    ? CvManagerScreen(
                        key: const ValueKey('cvs'),
                        accessToken:
                            widget.session.accessToken,
                      )
                    : _accountInfo(),
              ),

              const SizedBox(height: 35),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================
  // KHUNG THÔNG TIN CÁ NHÂN
  // =====================================

  Widget _profileHeader() {
    final name = widget.session.fullName.isEmpty
        ? 'Ứng viên Salio'
        : widget.session.fullName;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFE4F1FF),
            Color(0xFFF1F8FF),
          ],
        ),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar có chức năng thay đổi ảnh
          AccountAvatar(
            accessToken: widget.session.accessToken,
            fullName: name,
            radius: 43,
          ),

          const SizedBox(width: 20),

          // Thông tin tài khoản
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                const Text(
                  'HỒ SƠ ỨNG VIÊN',
                  style: TextStyle(
                    color: AppColors.blueDark,
                    fontSize: 11,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 8),

                // Họ và tên
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                // Email đăng nhập
                Text(
                  widget.session.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 8),

                // Hướng dẫn thay đổi avatar
                const Text(
                  'Nhấn vào ảnh để thay avatar',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // HỒ SƠ NGHỀ NGHIỆP
  // =====================================

  Widget _accountInfo() {
    return ProfessionalProfilePanel(
      key: const ValueKey('professional'),
      accessToken: widget.session.accessToken,
      fullName: widget.session.fullName,
      email: widget.session.email,
    );
  }
}