import 'package:flutter/material.dart';

import '../config/salio_assets.dart';
import '../theme/app_theme.dart';
import 'role_bottom_nav.dart';
import 'role_top_nav.dart';
import 'salio_banner.dart';

enum SalioAboutRole { candidate, recruiter, admin }

class SalioAboutScreen extends StatelessWidget {
  final SalioAboutRole role;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  const SalioAboutScreen({
    super.key,
    required this.role,
    required this.onPrimary,
    required this.onSecondary,
  });

  static const _ink = Color(0xFF24365A);
  static const _muted = Color(0xFF536781);
  static const _purple = Color(0xFF7566C6);
  static const _blue = Color(0xFF416CAA);
  static const _green = Color(0xFF267C6D);

  (String, String) get _labels => switch (role) {
    SalioAboutRole.candidate => ('Khám phá việc làm', 'Khám phá công ty'),
    SalioAboutRole.recruiter => ('Quản lý tin đăng', 'Quản lý ứng viên'),
    SalioAboutRole.admin => ('Về Dashboard', 'Quản lý báo cáo'),
  };

  static const _candidate = <_AboutFeature>[
    _AboutFeature(
      'Tìm việc phù hợp',
      'Tìm theo từ khóa, địa điểm, mức lương.',
      'Khám phá các tin đang tuyển, lọc theo nhu cầu và sắp xếp theo mức lương hoặc thời gian đăng. Lưu những vị trí bạn quan tâm để xem lại bất cứ lúc nào.',
      SalioAssets.aboutSearch,
      SalioAssets.salary,
      Icons.search_rounded,
    ),
    _AboutFeature(
      'Hồ sơ & CV',
      'Chuẩn bị hồ sơ nghề nghiệp của bạn.',
      'Cập nhật thông tin cá nhân, tải CV PDF, xem trước tài liệu và chọn CV phù hợp khi gửi đơn ứng tuyển.',
      SalioAssets.aboutCv,
      SalioAssets.cv,
      Icons.description_outlined,
    ),
    _AboutFeature(
      'Theo dõi ứng tuyển',
      'Nắm bắt tiến trình từng hồ sơ đã gửi.',
      'Xem thông tin đã nộp, trạng thái xử lý, rút đơn hoặc ứng tuyển lại khi hệ thống cho phép.',
      SalioAssets.applications,
      SalioAssets.newest,
      Icons.send_rounded,
    ),
    _AboutFeature(
      'Lịch phỏng vấn',
      'Chủ động quản lý các cuộc hẹn.',
      'Theo dõi lịch, xem thư mời, xác nhận tham gia hoặc gửi yêu cầu đổi lịch cho nhà tuyển dụng.',
      SalioAssets.interviews,
      SalioAssets.cv,
      Icons.event_available_outlined,
    ),
  ];

  static const _recruiter = <_AboutFeature>[
    _AboutFeature(
      'Đăng tin tuyển dụng',
      'Quản lý cơ hội nghề nghiệp doanh nghiệp.',
      'Tạo bản nháp, chỉnh sửa, thêm ảnh quảng bá, xuất bản và đóng tin tuyển dụng. Theo dõi danh sách tin theo trạng thái.',
      SalioAssets.aboutHiring,
      SalioAssets.recruiterJobs,
      Icons.work_outline_rounded,
    ),
    _AboutFeature(
      'Quản lý ứng viên',
      'Theo dõi hồ sơ theo từng vị trí.',
      'Xem hồ sơ và CV đã gửi, lọc theo vị trí hoặc trạng thái và cập nhật kết quả sơ tuyển.',
      SalioAssets.aboutApplicants,
      SalioAssets.recruiterApplicants,
      Icons.groups_outlined,
    ),
    _AboutFeature(
      'Thương hiệu doanh nghiệp',
      'Xây dựng hồ sơ công ty nổi bật.',
      'Cập nhật logo, ảnh bìa và giới thiệu doanh nghiệp. Hiển thị các vị trí đang tuyển và tiếp nhận đánh giá từ người dùng.',
      SalioAssets.companies,
      SalioAssets.recruiter,
      Icons.apartment_rounded,
    ),
    _AboutFeature(
      'Tổ chức phỏng vấn',
      'Kết nối với ứng viên đúng lúc.',
      'Đặt lịch, quản lý mẫu thư mời, xử lý phản hồi hoặc yêu cầu đổi lịch và ghi nhận kết quả tuyển dụng.',
      SalioAssets.recruiterInterviews,
      SalioAssets.interviews,
      Icons.calendar_month_outlined,
    ),
  ];

  Widget _actions() => Wrap(
    spacing: 12,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      FilledButton.icon(
        onPressed: onPrimary,
        style: FilledButton.styleFrom(
          backgroundColor: _purple,
          minimumSize: const Size(0, 48),
        ),
        icon: const Icon(Icons.arrow_forward_rounded, size: 19),
        label: Text(_labels.$1),
      ),
      OutlinedButton.icon(
        onPressed: onSecondary,
        style: OutlinedButton.styleFrom(
          foregroundColor: _purple,
          side: const BorderSide(color: _purple),
          minimumSize: const Size(0, 48),
        ),
        icon: const Icon(Icons.explore_outlined, size: 19),
        label: Text(_labels.$2),
      ),
    ],
  );

  Widget _heading(String kicker, String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        kicker,
        style: const TextStyle(
          color: _purple,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        title,
        style: const TextStyle(
          color: _ink,
          fontSize: 29,
          fontWeight: FontWeight.w800,
          height: 1.17,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        subtitle,
        style: const TextStyle(color: _muted, fontSize: 15, height: 1.6),
      ),
    ],
  );

  void _showFeature(BuildContext context, _AboutFeature f, Color accent) {
    showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 2.1,
                  child: _AboutPhoto(
                    path: f.image,
                    fallback: f.fallback,
                    icon: f.icon,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(f.icon, color: accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              f.title,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Đóng',
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        f.detail,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 15,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Đã hiểu'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _featureGrid(
    BuildContext context,
    List<_AboutFeature> features,
    Color accent,
  ) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 1000
          ? 4
          : box.maxWidth >= 500
          ? 2
          : 1;
      const gap = 16.0;
      final width = (box.maxWidth - (columns - 1) * gap) / columns;
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.start,
          children: [
            for (final f in features)
              SizedBox(
                width: width,
                child: _AboutFeatureCard(
                  feature: f,
                  accent: accent,
                  onTap: () => _showFeature(context, f, accent),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _roleSection(BuildContext context, {required bool candidate}) {
    final accent = candidate ? _blue : _green;
    final bg = candidate ? const Color(0xFFE3EDFC) : const Color(0xFFDDF2EB);
    final overview = _AboutFeature(
      candidate ? 'Dành cho ứng viên' : 'Dành cho nhà tuyển dụng',
      candidate
          ? 'Khám phá cơ hội, tự tin bước tiếp.'
          : 'Kết nối nhân tài, xây dựng đội ngũ.',
      candidate
          ? 'Salio hỗ trợ bạn tìm kiếm việc làm, chuẩn bị hồ sơ và theo dõi quá trình ứng tuyển trong cùng một không gian.'
          : 'Salio hỗ trợ doanh nghiệp quản lý tin đăng, hồ sơ ứng viên, lịch phỏng vấn và hồ sơ thương hiệu công ty.',
      candidate ? SalioAssets.aboutCandidate : SalioAssets.aboutRecruiter,
      candidate ? SalioAssets.welcome : SalioAssets.recruiter,
      candidate ? Icons.person_search_outlined : Icons.business_center_outlined,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          candidate ? '01 / HÀNH TRÌNH ỨNG VIÊN' : '02 / KHÔNG GIAN TUYỂN DỤNG',
          overview.title,
          overview.subtitle,
        ),
        const SizedBox(height: 20),
        _AboutInteractive(
          onTap: () => _showFeature(context, overview, accent),
          background: bg,
          accent: accent,
          builder: (active) => LayoutBuilder(
            builder: (context, box) {
              final photo = AspectRatio(
                aspectRatio: 1.85,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedScale(
                    scale: active && !MediaQuery.disableAnimationsOf(context)
                        ? 1.045
                        : 1,
                    duration: _aboutDuration(context),
                    child: _AboutPhoto(
                      path: overview.image,
                      fallback: overview.fallback,
                      icon: overview.icon,
                    ),
                  ),
                ),
              );
              final copy = Padding(
                padding: const EdgeInsets.all(26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(overview.icon, size: 34, color: accent),
                    const SizedBox(height: 13),
                    Text(
                      overview.subtitle,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      overview.detail,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.65,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tìm hiểu thêm',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: accent,
                        ),
                      ],
                    ),
                  ],
                ),
              );
              return Padding(
                padding: const EdgeInsets.all(12),
                child: box.maxWidth < 720
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [photo, copy],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (candidate) Expanded(child: photo),
                          Expanded(child: copy),
                          if (!candidate) Expanded(child: photo),
                        ],
                      ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        _featureGrid(context, candidate ? _candidate : _recruiter, accent),
      ],
    );
  }

  Widget _trustSection(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: const Color(0xFFECE6F8),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          '03 / QUẢN TRỊ HỆ THỐNG',
          'Cùng xây dựng cộng đồng tuyển dụng',
          'Các công cụ quản trị hỗ trợ kiểm duyệt nội dung, quản lý tài khoản và tiếp nhận phản ánh.',
        ),
        const SizedBox(height: 18),
        _featureGrid(context, const [
          _AboutFeature(
            'Quản lý tài khoản',
            'Theo dõi và quản lý tài khoản.',
            'Quản trị viên có thể tìm kiếm, xem chi tiết, khóa hoặc mở khóa tài khoản theo quyền được cấp.',
            SalioAssets.cv,
            SalioAssets.admin,
            Icons.manage_accounts_outlined,
          ),
          _AboutFeature(
            'Kiểm duyệt nội dung',
            'Quản lý doanh nghiệp, tin, danh mục.',
            'Kiểm tra doanh nghiệp và tin tuyển dụng, xử lý vi phạm và quản lý danh mục ngành nghề.',
            SalioAssets.companies,
            SalioAssets.admin,
            Icons.shield_outlined,
          ),
          _AboutFeature(
            'Xử lý phản ánh',
            'Theo dõi báo cáo từ người dùng.',
            'Xem chi tiết phản ánh, xác minh và cập nhật trạng thái xử lý báo cáo.',
            SalioAssets.recruiterReports,
            SalioAssets.admin,
            Icons.flag_outlined,
          ),
          _AboutFeature(
            'Thống kê hệ thống',
            'Theo dõi hoạt động trên Salio.',
            'Tổng hợp dữ liệu tài khoản, doanh nghiệp và hoạt động tuyển dụng trong Dashboard.',
            SalioAssets.admin,
            SalioAssets.welcome,
            Icons.insights_rounded,
          ),
        ], _purple),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = RoleTopNav.useTopNav(context);
    return ColoredBox(
      color: const Color(0xFFF5F8FE),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SalioBannerSlot(
              child: Stack(
                children: [
                  SalioBanner(
                    eyebrow: 'SALIO  /  KẾT NỐI CƠ HỘI NGHỀ NGHIỆP',
                    title: 'Cơ hội mới. Hành trình mới.',
                    subtitle:
                        'Khám phá tiềm năng của bạn và kết nối đúng người, đúng cơ hội cùng Salio.',
                    imagePath: SalioAssets.about,
                    pastel: true,
                    mobileMinHeight: 230,
                    actions: [_actions()],
                  ),
                  if (wide)
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: SizedBox(
                          height: 32,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00F5F8FE), Color(0xFFF5F8FE)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SalioContent(
              maxWidth: 1160,
              padding: EdgeInsets.fromLTRB(20, wide ? 34 : 24, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.asset(
                            SalioAssets.logo,
                            width: 68,
                            height: 68,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox(
                              width: 68,
                              height: 68,
                              child: Icon(
                                Icons.work_outline_rounded,
                                color: _purple,
                                size: 38,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _heading(
                            'VỀ CHÚNG TÔI',
                            'Salio là gì?',
                            'Nền tảng tuyển dụng giúp ứng viên và doanh nghiệp kết nối, quản lý hồ sơ và theo dõi hành trình tuyển dụng.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  _roleSection(context, candidate: true),
                  const SizedBox(height: 32),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 24),
                  _roleSection(context, candidate: false),
                  const SizedBox(height: 38),
                  _trustSection(context),
                  const SizedBox(height: 30),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE2E6FA), Color(0xFFD9EFE8)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _heading(
                          'BẮT ĐẦU NGAY',
                          'Một hành trình, nhiều cơ hội',
                          'Tiếp tục trải nghiệm những chức năng dành cho vai trò của bạn.',
                        ),
                        const SizedBox(height: 18),
                        _actions(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Center(
                    child: Text(
                      'SALIO · Nền tảng tuyển dụng và kết nối nghề nghiệp',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutFeature {
  final String title, subtitle, detail, image, fallback;
  final IconData icon;
  const _AboutFeature(
    this.title,
    this.subtitle,
    this.detail,
    this.image,
    this.fallback,
    this.icon,
  );
}

Duration _aboutDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 200);

/// Ảnh mới thiếu thì dùng ảnh cũ; nếu cả hai thiếu, dùng nền và icon.
class _AboutPhoto extends StatelessWidget {
  final String path, fallback;
  final IconData icon;
  const _AboutPhoto({
    required this.path,
    required this.fallback,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) => Image.asset(
    path,
    width: double.infinity,
    height: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => Image.asset(
      fallback,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => ColoredBox(
        color: const Color(0xFFE1E8F8),
        child: Center(child: Icon(icon, color: AppColors.purple, size: 48)),
      ),
    ),
  );
}

/// Hover: nâng thẻ, tăng bóng. Chạm/nhấn: thu nhẹ, ripple và mở nội dung.
class _AboutInteractive extends StatefulWidget {
  final VoidCallback onTap;
  final Color background, accent;
  final Widget Function(bool active) builder;
  const _AboutInteractive({
    required this.onTap,
    required this.background,
    required this.accent,
    required this.builder,
  });
  @override
  State<_AboutInteractive> createState() => _AboutInteractiveState();
}

class _AboutInteractiveState extends State<_AboutInteractive> {
  bool _hover = false, _pressed = false, _focused = false;
  @override
  Widget build(BuildContext context) {
    final duration = _aboutDuration(context);
    final active = _hover || _focused;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: duration == Duration.zero
            ? 1
            : _pressed
            ? .975
            : active
            ? 1.012
            : 1,
        duration: duration,
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: widget.background,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: active
                  ? widget.accent.withValues(alpha: .65)
                  : AppColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.accent.withValues(alpha: active ? .17 : .035),
                blurRadius: active ? 22 : 8,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: widget.background,
            borderRadius: BorderRadius.circular(21),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (mounted) setState(() => _pressed = v);
              },
              onFocusChange: (v) {
                if (mounted) setState(() => _focused = v);
              },
              child: widget.builder(active || _pressed),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutFeatureCard extends StatelessWidget {
  final _AboutFeature feature;
  final Color accent;
  final VoidCallback onTap;
  const _AboutFeatureCard({
    required this.feature,
    required this.accent,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => _AboutInteractive(
    onTap: onTap,
    background: Colors.white,
    accent: accent,
    builder: (active) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: AspectRatio(
            aspectRatio: 1.85,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AnimatedScale(
                scale: active && !MediaQuery.disableAnimationsOf(context)
                    ? 1.07
                    : 1,
                duration: _aboutDuration(context),
                curve: Curves.easeOut,
                child: _AboutPhoto(
                  path: feature.image,
                  fallback: feature.fallback,
                  icon: feature.icon,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Color.lerp(Colors.white, accent, .13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(feature.icon, color: accent, size: 22),
              ),
              const SizedBox(height: 11),
              Text(
                feature.title,
                style: const TextStyle(
                  color: Color(0xFF24365A),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                feature.subtitle,
                style: const TextStyle(
                  color: Color(0xFF536781),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Khám phá chức năng',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  AnimatedSlide(
                    offset: active && !MediaQuery.disableAnimationsOf(context)
                        ? const Offset(.14, 0)
                        : Offset.zero,
                    duration: _aboutDuration(context),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: accent,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Giữ RoleBottomNav hiện tại, cho cuộn ngang khi thêm tab khiến mobile thiếu chỗ.
class SalioAboutBottomNav extends StatefulWidget {
  final int index;
  final Color color;
  final List<RoleTab> tabs;
  final ValueChanged<int> onSelected;

  const SalioAboutBottomNav({
    super.key,
    required this.index,
    required this.color,
    required this.tabs,
    required this.onSelected,
  });

  @override
  State<SalioAboutBottomNav> createState() => _SalioAboutBottomNavState();
}

class _SalioAboutBottomNavState extends State<SalioAboutBottomNav> {
  final _controller = ScrollController();
  double _itemWidth = 80;

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (!position.hasContentDimensions) return;
      final left = widget.index * _itemWidth;
      final right = left + _itemWidth;
      final viewport = position.viewportDimension;
      final current = position.pixels;
      final desired = left < current
          ? left
          : right > current + viewport
          ? right - viewport
          : current;
      final target = desired.clamp(0.0, position.maxScrollExtent).toDouble();
      if ((target - current).abs() > 1) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant SalioAboutBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _revealSelected();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final minimum = widget.tabs.length * 80.0;
      final width = box.maxWidth >= minimum ? box.maxWidth : minimum;
      _itemWidth = width / widget.tabs.length;
      final nav = RoleBottomNav(
        index: widget.index,
        color: widget.color,
        tabs: widget.tabs,
        onSelected: widget.onSelected,
      );
      if (width <= box.maxWidth) return nav;
      return ColoredBox(
        color: Colors.white,
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: width, child: nav),
        ),
      );
    },
  );
}
