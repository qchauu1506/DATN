import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';

class WelcomeScreen extends StatelessWidget {
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  const WelcomeScreen({
    super.key,
    required this.onLogin,
    required this.onRegister,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 960;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      SizedBox(height: wide ? 46 : 30),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(flex: 11, child: _buildIntro(context)),
                            const SizedBox(width: 30),
                            const Expanded(
                              flex: 10,
                              child: _WelcomeHeroImage(),
                            ),
                          ],
                        )
                      else
                        Column(
                          children: [
                            _buildIntro(context),
                            const SizedBox(height: 28),
                            const _WelcomeHeroImage(),
                          ],
                        ),
                      const SizedBox(height: 38),
                      _buildHighlightStrip(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/salio_logo.png',
              width: 42,
              height: 42,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            const Text(
              'Salio',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: AppColors.navy,
              ),
            ),
          ],
        ),
        const Spacer(),
        TextButton(onPressed: onLogin, child: const Text('Đăng nhập')),
        const SizedBox(width: 8),
        FilledButton(onPressed: onRegister, child: const Text('Đăng ký ngay')),
      ],
    );
  }

  Widget _buildIntro(BuildContext context) {
    return Entrance(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(50),
            ),
            child: const Text(
              'NỀN TẢNG TUYỂN DỤNG HIỆN ĐẠI',
              style: TextStyle(
                color: AppColors.blueDark,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text.rich(
            TextSpan(
              children: const [
                TextSpan(text: 'Salio giúp bạn\n'),
                TextSpan(
                  text: 'tìm đúng việc,',
                  style: TextStyle(color: AppColors.blue),
                ),
                TextSpan(text: '\nđúng người, đúng thời điểm.'),
              ],
            ),
            style: Theme.of(
              context,
            ).textTheme.headlineLarge?.copyWith(height: 1.2, fontSize: 46),
          ),
          const SizedBox(height: 18),
          const Text(
            'Khám phá việc làm chất lượng, kết nối nhanh với nhà tuyển dụng, '
            'quản lý hồ sơ chuyên nghiệp và theo dõi toàn bộ hành trình nghề nghiệp '
            'trong một nền tảng trực quan, hiện đại và dễ dùng.',
            style: TextStyle(fontSize: 15, color: AppColors.muted, height: 1.8),
          ),
          const SizedBox(height: 28),
          Wrap(
            spacing: 14,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onRegister,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                icon: const Icon(Icons.rocket_launch_rounded, size: 21),
                label: const Text('Bắt đầu với Salio'),
              ),
              OutlinedButton.icon(
                onPressed: onLogin,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                icon: const Icon(Icons.login_rounded, size: 21),
                label: const Text('Tôi đã có tài khoản'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: const [
              _MiniStat(
                title: 'Tìm việc dễ hơn',
                subtitle: 'Khám phá nhanh',
                icon: Icons.travel_explore_rounded,
              ),
              _MiniStat(
                title: 'Quản lý hồ sơ',
                subtitle: 'Gọn gàng, rõ ràng',
                icon: Icons.description_outlined,
              ),
              _MiniStat(
                title: 'Theo dõi tiến trình',
                subtitle: 'Ứng tuyển thông minh',
                icon: Icons.route_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightStrip() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: const Wrap(
        spacing: 26,
        runSpacing: 16,
        alignment: WrapAlignment.spaceBetween,
        children: [
          _HighlightItem(
            icon: Icons.work_outline_rounded,
            text: 'Cơ hội việc làm đa dạng',
          ),
          _HighlightItem(
            icon: Icons.people_outline_rounded,
            text: 'Kết nối ứng viên & doanh nghiệp',
          ),
          _HighlightItem(
            icon: Icons.insights_outlined,
            text: 'Theo dõi quá trình tuyển dụng',
          ),
          _HighlightItem(
            icon: Icons.auto_awesome_rounded,
            text: 'Trải nghiệm hiện đại, dễ dùng',
          ),
        ],
      ),
    );
  }
}

class _WelcomeHeroImage extends StatelessWidget {
  const _WelcomeHeroImage();

  @override
  Widget build(BuildContext context) {
    return Entrance(
      child: SizedBox(
        height: 500,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(34),
              child: SizedBox(
                height: 500,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/welcome_banner.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFFDCEAFF),
                          child: const Center(
                            child: Icon(
                              Icons.image_outlined,
                              size: 70,
                              color: AppColors.blue,
                            ),
                          ),
                        );
                      },
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withOpacity(0.08),
                            Colors.black.withOpacity(0.45),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 22,
              right: 22,
              bottom: 22,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cùng Salio bứt phá hành trình sự nghiệp',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Nền tảng tuyển dụng hướng tới trải nghiệm hiện đại, '
                      'tập trung vào tốc độ, sự rõ ràng và tính chuyên nghiệp.',
                      style: TextStyle(color: AppColors.muted, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 22,
              right: 22,
              child: _FloatingCard(
                icon: Icons.verified_rounded,
                title: 'Chuyên nghiệp',
                subtitle: 'Trải nghiệm rõ ràng',
              ),
            ),
            Positioned(
              top: 110,
              left: 18,
              child: _FloatingCard(
                icon: Icons.flash_on_rounded,
                title: 'Nhanh chóng',
                subtitle: 'Đăng ký & ứng tuyển',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _FloatingCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.blue, size: 20),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const _MiniStat({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 185,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.blue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HighlightItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.blue, size: 18),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
