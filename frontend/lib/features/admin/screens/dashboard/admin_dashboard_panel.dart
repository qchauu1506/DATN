import 'package:flutter/material.dart';

import '../../data/admin_dashboard_api.dart';

class AdminDashboardPanel extends StatefulWidget {
  final String accessToken;
  final String dashboardPath;

  const AdminDashboardPanel({
    super.key,
    required this.accessToken,
    this.dashboardPath = '/api/admin/dashboard',
  });

  @override
  State<AdminDashboardPanel> createState() => _AdminDashboardPanelState();
}

class _DashboardMetric {
  final String title;
  final int? value;
  final IconData icon;
  final Color color;

  const _DashboardMetric(this.title, this.value, this.icon, this.color);
}

class _AdminDashboardPanelState extends State<AdminDashboardPanel> {
  static const _blue = Color(0xFF4889D7);
  static const _navy = Color(0xFF223852);
  static const _muted = Color(0xFF75849A);
  static const _border = Color(0xFFE2EAF4);
  static const _bg = Color(0xFFF5F8FC);

  late AdminDashboardApi _api;
  late Future<AdminDashboardSnapshot> _future;

  @override
  void initState() {
    super.initState();
    _initApi();
  }

  @override
  void didUpdateWidget(covariant AdminDashboardPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accessToken != widget.accessToken ||
        oldWidget.dashboardPath != widget.dashboardPath) {
      _initApi();
    }
  }

  void _initApi() {
    _api = AdminDashboardApi(
      accessToken: widget.accessToken,
      dashboardPath: widget.dashboardPath,
    );
    _future = _api.getOverview();
  }

  Future<void> _refresh() async {
    final request = _api.getOverview();
    setState(() => _future = request);
    try {
      await request;
    } catch (_) {
      // FutureBuilder hiển thị lỗi từ API.
    }
  }

  String _format(int? number) {
    if (number == null) return '—';
    final raw = number.toString();
    final formatted = raw.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return formatted;
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE9F3FF), Color(0xFFF7FAFF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: const Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.white,
            radius: 27,
            child: Icon(Icons.admin_panel_settings_outlined, color: _blue, size: 28),
          ),
          SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tổng quan hệ thống',
                    style: TextStyle(color: _navy, fontSize: 22,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('Theo dõi dữ liệu thực tế của Salio.',
                    style: TextStyle(color: _muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 13),
      child: Text(text,
          style: const TextStyle(color: _navy, fontSize: 18,
              fontWeight: FontWeight.w800)),
    );
  }

  Widget _metricCard(_DashboardMetric item, double width) {
    return SizedBox(
      width: width,
      child: Container(
        constraints: const BoxConstraints(minHeight: 136),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _border),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(item.icon, size: 22, color: item.color),
            ),
            const SizedBox(height: 11),
            Text(_format(item.value),
                style: const TextStyle(
                  color: _navy, fontWeight: FontWeight.w800, fontSize: 27,
                )),
            const SizedBox(height: 3),
            Text(item.title,
                style: const TextStyle(color: _muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _metricGrid(List<_DashboardMetric> items) {
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final columns = constraints.maxWidth >= 800
          ? 4
          : constraints.maxWidth >= 490
              ? 2
              : 1;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: items.map((item) => _metricCard(item, width)).toList(),
      );
    });
  }

  Widget _overview(AdminDashboardSnapshot data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Người dùng & doanh nghiệp'),
        _metricGrid([
          _DashboardMetric('Tài khoản', data.totalUsers,
              Icons.people_outline, _blue),
          _DashboardMetric('Ứng viên', data.totalCandidates,
              Icons.person_search_outlined, const Color(0xFF488B77)),
          _DashboardMetric('Nhà tuyển dụng', data.totalRecruiters,
              Icons.badge_outlined, const Color(0xFF9872C4)),
          _DashboardMetric('Công ty', data.totalCompanies,
              Icons.apartment_outlined, const Color(0xFFC29249)),
        ]),
        _sectionTitle('Tuyển dụng'),
        _metricGrid([
          _DashboardMetric('Tổng tin tuyển dụng', data.totalJobs,
              Icons.work_outline_rounded, _blue),
          _DashboardMetric('Tin đang xuất bản', data.publishedJobs,
              Icons.campaign_outlined, const Color(0xFF488B77)),
          _DashboardMetric('Lượt ứng tuyển', data.totalApplications,
              Icons.description_outlined, const Color(0xFF9872C4)),
        ]),
        _sectionTitle('Kiểm duyệt & báo cáo'),
        _metricGrid([
          _DashboardMetric('Tổng báo cáo', data.totalReports,
              Icons.report_outlined, const Color(0xFFB97A45)),
          _DashboardMetric('Báo cáo chờ xử lý', data.pendingReports,
              Icons.pending_actions_outlined, const Color(0xFFBF6873)),
        ]),
        const Padding(
          padding: EdgeInsets.only(top: 18, bottom: 12),
          child: Text('Dấu “—” nghĩa là API chưa cung cấp trường đó, '
              'không có nghĩa là số lượng bằng 0.',
              style: TextStyle(color: _muted, fontSize: 12)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _bg,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1030),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(),
                    const SizedBox(height: 16),
                    Row(children: [
                      const Expanded(
                        child: Text('Dữ liệu quản trị',
                            style: TextStyle(color: _navy,
                                fontWeight: FontWeight.w800, fontSize: 17)),
                      ),
                      IconButton(
                        tooltip: 'Tải lại',
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh_rounded, color: _blue),
                      ),
                    ]),
                    FutureBuilder<AdminDashboardSnapshot>(
                      future: _future,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Padding(
                            padding: EdgeInsets.all(45),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(children: [
                              const Icon(Icons.error_outline_rounded,
                                  color: Color(0xFFBD6171), size: 39),
                              const SizedBox(height: 12),
                              Text('${snapshot.error}', textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _refresh,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Thử lại'),
                              ),
                            ]),
                          );
                        }
                        return _overview(snapshot.data!);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
