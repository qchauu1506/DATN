import 'package:flutter/material.dart';

import '../../data/admin_user_api.dart';
import '../../data/admin_user_activity_api.dart';
import 'admin_user_avatar.dart';

// Được tách từ admin_users_panel.dart của người dùng.
// Giữ nguyên các trường hồ sơ và logic khóa/mở khóa.

class AdminUserDetailScreen extends StatefulWidget {
  final String accessToken;
  final String userId;

  const AdminUserDetailScreen({
    super.key,
    required this.accessToken,
    required this.userId,
  });

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  static const _purple = Color(0xFF7566C6);
  static const _navy = Color(0xFF24365A);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);
  static const _surface = Color(0xFFF5F7FE);
  static const _softPurple = Color(0xFFF0EDFF);

  late final AdminUserApi _api;
  late Future<AdminUserInsights> _future;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = AdminUserApi(widget.accessToken);
    _future = _api.getInsights(widget.userId);
  }

  void _reload() {
    setState(() => _future = _api.getInsights(widget.userId));
  }

  String _date(DateTime? date) {
    if (date == null) return 'Chưa cung cấp';
    final local = date.toLocal();
    String pad(int n) => '$n'.padLeft(2, '0');
    return '${pad(local.day)}/${pad(local.month)}/${local.year} '
        '${pad(local.hour)}:${pad(local.minute)}';
  }

  // Mỗi trường hiển thị như một ô dữ liệu: dễ quét hơn danh sách văn bản dài.
  Widget _field(String label, String value) {
    final shown = value.trim().isEmpty ? 'Chưa cung cấp' : value;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEBEFF7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(
            color: _muted, fontSize: 12, fontWeight: FontWeight.w600,
          )),
          const SizedBox(height: 6),
          SelectableText(shown, style: TextStyle(
            color: shown == 'Chưa cung cấp' ? _muted : _navy,
            fontSize: 14, fontWeight: FontWeight.w600, height: 1.45,
          )),
        ],
      ),
    );
  }

  Widget _fieldGrid(List<MapEntry<String, String>> fields) {
    return LayoutBuilder(builder: (context, constraints) {
      final twoColumns = constraints.maxWidth >= 600;
      final width = twoColumns
          ? (constraints.maxWidth - 12) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final entry in fields)
            SizedBox(width: width, child: _field(entry.key, entry.value)),
        ],
      );
    });
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
        boxShadow: [BoxShadow(
          color: _navy.withValues(alpha: 0.035),
          blurRadius: 16,
          offset: const Offset(0, 5),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: _softPurple,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: _purple),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                  color: _navy, fontSize: 17, fontWeight: FontWeight.w800,
                )),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(
                    color: _muted, fontSize: 12, height: 1.4,
                  )),
                ],
              ],
            )),
          ]),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }

  String _fieldLabel(String key) {
    const labels = <String, String>{
      'fullName': 'Họ và tên',
      'phone': 'Số điện thoại',
      'phoneNumber': 'Số điện thoại',
      'gender': 'Giới tính',
      'dateOfBirth': 'Ngày sinh',
      'birthDate': 'Ngày sinh',
      'address': 'Địa chỉ',
      'city': 'Thành phố',
      'province': 'Tỉnh/thành',
      'country': 'Quốc gia',
      'location': 'Nơi ở / làm việc',
      'targetLocation': 'Nơi muốn làm việc',
      'headline': 'Tiêu đề nghề nghiệp',
      'summary': 'Giới thiệu bản thân',
      'bio': 'Tiểu sử',
      'about': 'Giới thiệu',
      'position': 'Vị trí',
      'targetPosition': 'Vị trí mong muốn',
      'currentPosition': 'Vị trí hiện tại',
      'jobTitle': 'Chức danh',
      'industry': 'Lĩnh vực / ngành nghề',
      'yearsOfExperience': 'Số năm kinh nghiệm',
      'experienceYears': 'Số năm kinh nghiệm',
      'skills': 'Kỹ năng',
      'education': 'Học vấn',
      'educations': 'Học vấn',
      'experience': 'Kinh nghiệm',
      'experiences': 'Kinh nghiệm',
      'workExperience': 'Kinh nghiệm làm việc',
      'workExperiences': 'Kinh nghiệm làm việc',
      'certifications': 'Chứng chỉ',
      'languages': 'Ngoại ngữ',
      'projects': 'Dự án',
      'portfolio': 'Portfolio',
      'portfolioUrl': 'Portfolio',
      'linkedin': 'LinkedIn',
      'linkedIn': 'LinkedIn',
      'linkedinUrl': 'LinkedIn',
      'github': 'GitHub',
      'githubUrl': 'GitHub',
      'website': 'Website',
      'expectedSalary': 'Lương mong muốn',
      'salaryExpectation': 'Lương mong muốn',
      'employmentType': 'Loại việc làm',
      'workplaceType': 'Hình thức làm việc',
      'careerObjective': 'Mục tiêu nghề nghiệp',
      'professionalProfile': 'Hồ sơ nghề nghiệp',
      'preferences': 'Nguyện vọng',
      'socialLinks': 'Liên kết',
      'name': 'Tên công ty',
      'description': 'Giới thiệu công ty',
      'companySize': 'Quy mô công ty',
      'size': 'Quy mô công ty',
      'industryName': 'Ngành nghề',
      'taxCode': 'Mã số thuế',
      'foundedYear': 'Năm thành lập',
      'logoUrl': 'Logo công ty',
      'coverUrl': 'Ảnh bìa công ty',
      'facebookUrl': 'Facebook',
      'benefits': 'Quyền lợi',
      'createdAt': 'Ngày tạo hồ sơ',
      'updatedAt': 'Cập nhật hồ sơ',
      'applications': 'Lượt ứng tuyển',
      'jobs': 'Số tin đã tạo',
      'cvs': 'Số CV đã tải lên',
      'recentCvs': 'CV gần đây',
      'recentApplications': 'Đơn ứng tuyển gần đây',
      'recentJobs': 'Tin tuyển dụng gần đây',
      'title': 'Tiêu đề',
      'originalFileName': 'Tên file',
      'companyName': 'Công ty',
      'status': 'Trạng thái',
      'fileSize': 'Dung lượng (byte)',
    };
    return labels[key] ?? key;
  }

  String _valueText(dynamic value) {
    if (value == null) return 'Chưa cung cấp';
    if (value is bool) return value ? 'Có' : 'Không';
    if (value is List) {
      if (value.isEmpty) return 'Chưa cập nhật';
      return value.map((item) => _valueText(item)).join('\n• ');
    }
    if (value is Map) {
      if (value.isEmpty) return 'Chưa cập nhật';
      return value.entries
          .map((e) => '${_fieldLabel(e.key.toString())}: ${_valueText(e.value)}')
          .join('\n');
    }
    final text = value.toString().trim();
    if (text.isEmpty) return 'Chưa cung cấp';
    final date = DateTime.tryParse(text);
    if (date != null && text.contains('T')) return _date(date);
    return text;
  }

  // Vẫn hiển thị tất cả dữ liệu mà API trả về, kể cả trường mới.
  Widget _detailsSection(
    String heading,
    Map<String, dynamic> values, {
    IconData icon = Icons.badge_outlined,
    String? subtitle,
  }) {
    return _sectionCard(
      title: heading,
      icon: icon,
      subtitle: subtitle,
      child: values.isEmpty
          ? const Text('Chưa cập nhật thông tin ở mục này.',
              style: TextStyle(color: _muted, height: 1.5))
          : _fieldGrid([
              for (final field in values.entries)
                MapEntry(_fieldLabel(field.key), _valueText(field.value)),
            ]),
    );
  }

  // Chia hồ sơ thành nhóm dễ đọc mà không làm mất trường từ Backend.
  List<Widget> _profileSections(Map<String, dynamic> profile) {
    if (profile.isEmpty) {
      return [
        _detailsSection('Hồ sơ ứng viên', profile,
            icon: Icons.account_box_outlined),
      ];
    }

    const groups = <({String title, IconData icon, List<String> keys})>[
      (
        title: 'Thông tin cá nhân',
        icon: Icons.person_outline_rounded,
        keys: [
          'fullName', 'phone', 'phoneNumber', 'gender', 'dateOfBirth',
          'birthDate', 'address', 'city', 'province', 'country', 'location',
        ],
      ),
      (
        title: 'Định hướng nghề nghiệp',
        icon: Icons.track_changes_rounded,
        keys: [
          'targetLocation', 'headline', 'summary', 'bio', 'about', 'position',
          'targetPosition', 'currentPosition', 'jobTitle', 'industry',
          'yearsOfExperience', 'experienceYears', 'expectedSalary',
          'salaryExpectation', 'employmentType', 'workplaceType',
          'careerObjective', 'professionalProfile', 'preferences',
        ],
      ),
      (
        title: 'Học vấn, kỹ năng & kinh nghiệm',
        icon: Icons.school_outlined,
        keys: [
          'skills', 'education', 'educations', 'experience', 'experiences',
          'workExperience', 'workExperiences', 'certifications',
          'languages', 'projects',
        ],
      ),
      (
        title: 'Liên kết & portfolio',
        icon: Icons.link_rounded,
        keys: [
          'portfolio', 'portfolioUrl', 'linkedin', 'linkedIn',
          'linkedinUrl', 'github', 'githubUrl', 'website', 'socialLinks',
        ],
      ),
    ];
    final covered = <String>{};
    final sections = <Widget>[];
    for (final group in groups) {
      final entries = <String, dynamic>{};
      for (final key in group.keys) {
        if (profile.containsKey(key)) {
          entries[key] = profile[key];
          covered.add(key);
        }
      }
      if (entries.isNotEmpty) {
        sections.add(_detailsSection(group.title, entries, icon: group.icon));
      }
    }
    final remaining = <String, dynamic>{
      for (final entry in profile.entries)
        if (!covered.contains(entry.key)) entry.key: entry.value,
    };
    if (remaining.isNotEmpty) {
      sections.add(_detailsSection('Thông tin bổ sung', remaining,
          icon: Icons.tune_outlined));
    }
    return sections;
  }

  Widget _pill(String label, IconData icon, {bool active = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: active
            ? const Color(0xFFC5F3E6) : const Color(0xFFFFDDCB)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(
          color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12,
        )),
      ]),
    );
  }

  Widget _hero(AdminManagedUser user) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF233F6C), Color(0xFF5D65B8), Color(0xFF8B83D5)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(children: [
          Positioned(right: -36, top: -55,
            child: IgnorePointer(child: Icon(
              Icons.circle, size: 210,
              color: Colors.white.withValues(alpha: 0.055),
            )),
          ),
          Positioned(right: 78, bottom: -65,
            child: IgnorePointer(child: Icon(
              Icons.circle, size: 155,
              color: Colors.white.withValues(alpha: 0.045),
            )),
          ),
          Padding(
            padding: const EdgeInsets.all(23),
            child: LayoutBuilder(builder: (context, constraints) {
              final narrow = constraints.maxWidth < 520;
              final avatar = Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.55), width: 1.5,
                  ),
                ),
                child: AdminUserAvatar(
                  key: ValueKey('detail-${user.id}'),
                  accessToken: widget.accessToken,
                  userId: user.id,
                  role: user.role,
                  radius: narrow ? 36 : 42,
                ),
              );
              final identity = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('HỒ SƠ TÀI KHOẢN', style: TextStyle(
                    color: Color(0xFFDDE7FF), letterSpacing: 1.4,
                    fontSize: 11, fontWeight: FontWeight.w800,
                  )),
                  const SizedBox(height: 7),
                  Text(user.fullName.trim().isEmpty
                      ? 'Chưa cập nhật họ tên' : user.fullName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: narrow ? 21 : 27,
                        fontWeight: FontWeight.w800, height: 1.2,
                      )),
                  const SizedBox(height: 5),
                  SelectableText(user.email, style: const TextStyle(
                    color: Color(0xFFE9EDFF), fontSize: 13,
                  )),
                  const SizedBox(height: 13),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _pill(user.roleLabel, Icons.badge_outlined),
                    _pill(user.statusLabel,
                        user.status == 'active'
                            ? Icons.verified_rounded : Icons.lock_outline_rounded,
                        active: user.status == 'active'),
                  ]),
                ],
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (narrow) ...[
                    avatar,
                    const SizedBox(height: 14),
                    identity,
                  ] else
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      avatar,
                      const SizedBox(width: 18),
                      Expanded(child: identity),
                    ]),
                  const SizedBox(height: 18),
                  Container(height: 1,
                    color: Colors.white.withValues(alpha: 0.19)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 18, runSpacing: 8, children: [
                    _heroFact(Icons.calendar_month_outlined,
                        'Tham gia: ${_date(user.createdAt)}'),
                    _heroFact(Icons.update_rounded,
                        'Cập nhật: ${_date(user.updatedAt)}'),
                  ]),
                ],
              );
            }),
          ),
        ]),
      ),
    );
  }

  Widget _heroFact(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: const Color(0xFFDDE7FF)),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(
        color: Color(0xFFE8EEFF), fontSize: 12,
      )),
    ],
  );

  Future<void> _changeStatus(AdminManagedUser user) async {
    if (_saving || user.role == 'admin') return;
    final nextStatus = user.status == 'active' ? 'suspended' : 'active';
    final willSuspend = nextStatus == 'suspended';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(willSuspend ? 'Khóa tài khoản?' : 'Mở khóa tài khoản?'),
        content: Text(
          willSuspend
              ? 'Tài khoản ${user.email} sẽ không thể sử dụng Salio. '
                  'Phiên đăng nhập hiện có cũng sẽ bị vô hiệu hóa. '
                  'Bạn có chắc muốn khóa?'
              : 'Cho phép ${user.email} hoạt động trở lại?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(willSuspend ? 'Khóa tài khoản' : 'Mở khóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.updateStatus(user.id, nextStatus);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _informationTab(AdminUserInsights insights) {
    final user = insights.user;
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _future;
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
        children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hero(user),
                _sectionCard(
                  title: 'Thông tin tài khoản',
                  icon: Icons.account_circle_outlined,
                  subtitle: 'Thông tin đăng ký và trạng thái sử dụng Salio',
                  child: _fieldGrid([
                    MapEntry('Họ và tên', user.fullName),
                    MapEntry('Email', user.email),
                    MapEntry('Số điện thoại tài khoản', user.phone),
                    MapEntry('Vai trò', user.roleLabel),
                    MapEntry('Trạng thái', user.statusLabel),
                    MapEntry('Ngày tạo tài khoản', _date(user.createdAt)),
                    MapEntry('Cập nhật tài khoản', _date(user.updatedAt)),
                    MapEntry('Mã tài khoản', user.id),
                  ]),
                ),
                if (user.role == 'candidate')
                  ..._profileSections(insights.profile),
                if (user.role == 'recruiter')
                  _detailsSection('Thông tin công ty quản lý', insights.company,
                    icon: Icons.apartment_rounded,
                    subtitle: 'Chi tiết công ty thuộc tài khoản nhà tuyển dụng'),
                _sectionCard(
                  title: 'Quản lý trạng thái tài khoản',
                  icon: Icons.admin_panel_settings_outlined,
                  subtitle: 'Thao tác quản trị có hiệu lực với quyền truy cập của người dùng',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_error != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1F2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(_error!, style: const TextStyle(
                            color: Color(0xFFB94759), fontSize: 13,
                          )),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12, runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: user.status == 'active'
                                  ? const Color(0xFFAF4F60) : _purple,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 19, vertical: 16,
                              ),
                            ),
                            onPressed: _saving || user.role == 'admin'
                                ? null : () => _changeStatus(user),
                            icon: _saving
                                ? const SizedBox(
                                    width: 18, height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2,
                                    ),
                                  )
                                : Icon(user.status == 'active'
                                    ? Icons.lock_outline_rounded
                                    : Icons.lock_open_rounded),
                            label: Text(user.status == 'active'
                                ? 'Khóa tài khoản' : 'Mở khóa tài khoản'),
                          ),
                          const Text(
                            'Khi khóa, phiên đăng nhập cũ sẽ bị vô hiệu hóa. '
                            'Sau khi mở khóa, người dùng cần đăng nhập lại.',
                            style: TextStyle(color: _muted, fontSize: 12,
                                height: 1.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Chi tiết tài khoản', style: TextStyle(
          color: _navy, fontSize: 18, fontWeight: FontWeight.w800,
        )),
        actions: [
          IconButton(
            tooltip: 'Tải lại thông tin',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded, color: _purple),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<AdminUserInsights>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: _purple));
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.cloud_off_rounded, size: 52, color: _muted),
                const SizedBox(height: 15),
                Text('Không tải được tài khoản: '
                    '${snapshot.error ?? "Chưa có dữ liệu"}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _navy)),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Thử lại'),
                ),
              ]),
            ));
          }

          final insights = snapshot.data!;
          return DefaultTabController(
            length: 2,
            child: Column(children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                color: Colors.white,
                child: Center(child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _softPurple,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: TabBar(
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicatorPadding: const EdgeInsets.all(5),
                      indicator: BoxDecoration(
                        color: _purple,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: _navy,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13,
                      ),
                      tabs: const [
                        Tab(icon: Icon(Icons.badge_outlined, size: 20),
                            text: 'Thông tin'),
                        Tab(icon: Icon(Icons.history_rounded, size: 20),
                            text: 'Hoạt động'),
                      ],
                    ),
                  ),
                )),
              ),
              Expanded(child: TabBarView(children: [
                _informationTab(insights),
                _ActivityTab(
                  accessToken: widget.accessToken,
                  userId: widget.userId,
                  role: insights.user.role,
                  overview: _detailsSection(
                    'Thống kê và hoạt động gần đây', insights.activity,
                    icon: Icons.insights_rounded,
                    subtitle: 'Tổng hợp từ dữ liệu đã lưu trên Salio',
                  ),
                ),
              ])),
            ]),
          );
        },
      ),
    );
  }


}

// Tab hoạt động: lọc theo khoảng ngày, loại hoạt động và phân trang.
class _ActivityTab extends StatefulWidget {
  final String accessToken;
  final String userId;
  final String role;
  final Widget overview;

  const _ActivityTab({
    required this.accessToken,
    required this.userId,
    required this.role,
    required this.overview,
  });

  @override
  State<_ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<_ActivityTab>
    with AutomaticKeepAliveClientMixin<_ActivityTab> {
  static const _purple = Color(0xFF7566C6);
  static const _navy = Color(0xFF24365A);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);

  late final AdminUserActivityApi _api;
  List<AdminUserActivity> _items = [];
  DateTimeRange? _dateRange;
  String _type = 'all';
  String? _error;
  bool _loading = false;
  int _page = 1;
  int _limit = 10;
  int _total = 0;
  int _totalPages = 1;
  int _requestVersion = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _api = AdminUserActivityApi(widget.accessToken);
    _load();
  }

  Future<void> _load() async {
    final request = ++_requestVersion;
    setState(() { _loading = true; _error = null; });
    try {
      final response = await _api.list(
        userId: widget.userId,
        page: _page,
        limit: _limit,
        type: _type,
        from: _dateRange?.start,
        to: _dateRange?.end,
      );
      if (!mounted || request != _requestVersion) return;
      setState(() {
        _items = response.items;
        _total = response.total;
        _totalPages = response.totalPages < 1 ? 1 : response.totalPages;
      });
    } catch (error) {
      if (!mounted || request != _requestVersion) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted && request == _requestVersion) {
        setState(() => _loading = false);
      }
    }
  }

  void _filterType(String? value) {
    if (value == null || value == _type) return;
    setState(() { _type = value; _page = 1; });
    _load();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _dateRange,
      helpText: 'Chọn khoảng ngày cần xem hoạt động',
      saveText: 'Áp dụng',
      cancelText: 'Hủy',
    );
    if (!mounted || result == null) return;
    setState(() { _dateRange = result; _page = 1; });
    _load();
  }

  void _resetDates() {
    if (_dateRange == null) return;
    setState(() { _dateRange = null; _page = 1; });
    _load();
  }

  String _day(DateTime date) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  String _time(DateTime? date) {
    if (date == null) return 'Không có thời gian';
    final local = date.toLocal();
    String two(int n) => '$n'.padLeft(2, '0');
    return '${_day(local)} · ${two(local.hour)}:${two(local.minute)}';
  }

  IconData _icon(String type) => switch (type) {
    'account' => Icons.person_add_alt_1_outlined,
    'application' => Icons.send_outlined,
    'cv' => Icons.description_outlined,
    'company' => Icons.apartment_rounded,
    'job' => Icons.work_outline_rounded,
    _ => Icons.history_rounded,
  };

  String _typeLabel(String type) => switch (type) {
    'account' => 'Tạo tài khoản',
    'application' => 'Ứng tuyển',
    'cv' => 'CV',
    'company' => 'Công ty',
    'job' => 'Tin tuyển dụng',
    _ => 'Hoạt động',
  };

  String _statusLabel(String status) => switch (status) {
    'submitted' => 'Đã ứng tuyển',
    'reviewing' => 'Đang xem xét',
    'shortlisted' => 'Đã chọn lọc',
    'interviewing' => 'Đang phỏng vấn',
    'hired' => 'Đã tuyển',
    'rejected' => 'Từ chối',
    'withdrawn' => 'Đã rút đơn',
    'draft' => 'Bản nháp',
    'published' => 'Đã đăng',
    'closed' => 'Đã đóng',
    'active' => 'Đang hoạt động',
    'suspended' => 'Đã khóa',
    _ => status,
  };

  Widget _activityRow(AdminUserActivity item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 43, height: 43,
            decoration: BoxDecoration(
              color: const Color(0xFFF0EDFF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_icon(item.type), color: _purple, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: const TextStyle(
                color: _navy, fontWeight: FontWeight.w800, fontSize: 14,
              )),
              const SizedBox(height: 5),
              Wrap(spacing: 7, runSpacing: 6, children: [
                _eventChip(_typeLabel(item.type),
                    const Color(0xFF6658AE), const Color(0xFFF1EFFF)),
                if (item.status.trim().isNotEmpty)
                  _eventChip(_statusLabel(item.status),
                      const Color(0xFF2D796D), const Color(0xFFE9F8F4)),
              ]),
              if (item.description.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(item.description, style: const TextStyle(
                  color: _muted, fontSize: 13, height: 1.45,
                )),
              ],
              const SizedBox(height: 9),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.schedule_rounded, size: 14, color: _muted),
                const SizedBox(width: 5),
                Flexible(child: Text(_time(item.at), style: const TextStyle(
                  color: _muted, fontSize: 12,
                ))),
              ]),
            ],
          )),
        ],
      ),
    );
  }

  Widget _eventChip(String label, Color foreground, Color background) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: TextStyle(
        color: foreground, fontSize: 11, fontWeight: FontWeight.w700,
      )),
    );
  }

  Widget _filters() {
    final options = <String, String>{
      'all': 'Tất cả hoạt động',
      'account': 'Tạo tài khoản',
      if (widget.role == 'candidate') ...{
        'application': 'Ứng tuyển',
        'cv': 'Tải CV',
      },
      if (widget.role == 'recruiter') ...{
        'company': 'Tạo công ty',
        'job': 'Tạo tin tuyển dụng',
      },
    };
    final rangeText = _dateRange == null
        ? 'Lọc theo ngày'
        : '${_day(_dateRange!.start)} – ${_day(_dateRange!.end)}';

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 9,
        children: [
          SizedBox(
            width: 205,
            child: DropdownButtonFormField<String>(
              key: ValueKey('$_type-${widget.role}'),
              initialValue: _type,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Loại hoạt động',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: options.entries.map((entry) => DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              )).toList(),
              onChanged: _loading ? null : _filterType,
            ),
          ),
          OutlinedButton.icon(
            onPressed: _loading ? null : _pickDates,
            icon: const Icon(Icons.date_range_outlined, size: 18),
            label: Text(rangeText),
          ),
          if (_dateRange != null)
            TextButton.icon(
              onPressed: _loading ? null : _resetDates,
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Xóa lọc ngày'),
            ),
          IconButton(
            tooltip: 'Tải lại hoạt động',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, color: _purple),
          ),
        ],
      ),
    );
  }

  Widget _pager() {
    final first = _total == 0 ? 0 : (_page - 1) * _limit + 1;
    final last = (_page * _limit).clamp(0, _total);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 12,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Số dòng:', style: TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: _limit,
                items: const [5, 10, 20, 50]
                    .map((n) => DropdownMenuItem(value: n, child: Text('$n')))
                    .toList(),
                onChanged: _loading ? null : (value) {
                  if (value == null || value == _limit) return;
                  setState(() { _limit = value; _page = 1; });
                  _load();
                },
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$first–$last / $_total',
                  style: const TextStyle(color: _muted, fontSize: 12)),
              IconButton(
                tooltip: 'Trang trước',
                onPressed: _loading || _page == 1 ? null : () {
                  setState(() => _page--);
                  _load();
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Text('$_page/$_totalPages',
                  style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
              IconButton(
                tooltip: 'Trang sau',
                onPressed: _loading || _page >= _totalPages ? null : () {
                  setState(() => _page++);
                  _load();
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
        children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE9E8FE), Color(0xFFF6F8FF)],
                    ),
                    borderRadius: BorderRadius.circular(21),
                    border: Border.all(color: _border),
                  ),
                  child: Row(children: [
                    Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.history_edu_rounded,
                          color: _purple, size: 24),
                    ),
                    const SizedBox(width: 13),
                    const Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nhật ký hoạt động', style: TextStyle(
                          color: _navy, fontWeight: FontWeight.w800,
                          fontSize: 19,
                        )),
                        SizedBox(height: 4),
                        Text('Theo dõi các sự kiện và lọc theo thời gian',
                          style: TextStyle(color: _muted, fontSize: 12)),
                      ],
                    )),
                  ]),
                ),
                const SizedBox(height: 16),
                widget.overview,
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                        child: Row(children: [
                          const Icon(Icons.filter_list_rounded,
                              color: _purple, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(child: Text('Bộ lọc hoạt động',
                              style: TextStyle(
                                color: _navy, fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ))),
                          Text('$_total sự kiện', style: const TextStyle(
                            color: _muted, fontSize: 12,
                          )),
                        ]),
                      ),
                      _filters(),
                      const Divider(height: 1, color: _border),
                      if (_loading)
                        const Center(child: Padding(
                          padding: EdgeInsets.all(35),
                          child: CircularProgressIndicator(color: _purple),
                        ))
                      else if (_error != null)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(children: [
                            Text(_error!, style: const TextStyle(
                              color: Color(0xFFB94759),
                            )),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Thử lại'),
                            ),
                          ]),
                        )
                      else if (_items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 18, vertical: 32),
                          child: Column(children: [
                            Icon(Icons.event_busy_outlined,
                                size: 34, color: _muted),
                            SizedBox(height: 10),
                            Text('Không có hoạt động trong khoảng đã chọn.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: _muted)),
                          ]),
                        )
                      else
                        for (final item in _items) ...[
                          _activityRow(item),
                          const Divider(height: 1, color: _border),
                        ],
                      const Divider(height: 1, color: _border),
                      _pager(),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 15, bottom: 14),
                  child: Text(
                    'Nhật ký hiển thị các sự kiện có mốc thời gian được lưu '
                    'trong MongoDB. Các thao tác chưa có lịch sử riêng sẽ không '
                    'xuất hiện. Bộ lọc ngày sử dụng múi giờ Việt Nam (UTC+7).',
                    style: TextStyle(
                      fontSize: 12, color: _muted, height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }
}
