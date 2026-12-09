import 'package:flutter/material.dart';
import '../../../../core/config/salio_assets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../shared/reports/user_report_api.dart';
import '../../widgets/recruiter_page_banner.dart';

/// Màn hình riêng của Recruiter; không thay đổi màn hình báo cáo dùng chung.
class RecruiterReportsScreen extends StatefulWidget {
  final String accessToken;
  const RecruiterReportsScreen({super.key, required this.accessToken});
  @override
  State<RecruiterReportsScreen> createState() => _RecruiterReportsScreenState();
}

class _RecruiterReportsScreenState extends State<RecruiterReportsScreen> {
  late final UserReportApi _api;
  List<MyReport> _reports = [];
  int _page = 1, _limit = 10, _total = 0, _pages = 1, _version = 0;
  String _status = '';
  bool _loading = true;
  String? _error;
  static const _statuses = {'': 'Tất cả', 'pending': 'Chờ xử lý', 'reviewing': 'Đang xem xét', 'resolved': 'Đã giải quyết', 'dismissed': 'Đã bác bỏ'};

  @override
  void initState() {
    super.initState();
    _api = UserReportApi(accessToken: widget.accessToken, role: 'recruiter');
    _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    final page = _page, limit = _limit, status = _status;
    setState(() { _loading = true; _error = null; });
    try {
      List<MyReport> reports;
      int total, pages;
      if (status.isEmpty) {
        final result = await _api.getMine(page: page, limit: limit);
        reports = result.reports; total = result.total; pages = result.totalPages;
      } else {
        // API hiện tại chưa hỗ trợ status. Lọc tất cả các trang, không chỉ trang đang xem.
        final matches = <MyReport>[];
        var next = 1;
        while (true) {
          final result = await _api.getMine(page: next, limit: 20);
          if (!mounted || version != _version) return;
          matches.addAll(result.reports.where((r) => r.status == status));
          if (next >= result.totalPages || result.reports.isEmpty) break;
          next++;
        }
        total = matches.length;
        pages = (total / limit).ceil();
        reports = matches.skip((page - 1) * limit).take(limit).toList();
      }
      if (!mounted || version != _version) return;
      setState(() { _reports = reports; _total = total; _pages = pages < 1 ? 1 : pages; });
      if (page > _pages) { setState(() => _page = _pages); await _load(); }
    } catch (error) {
      if (mounted && version == _version) setState(() => _error = error.toString());
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  void _changePage(int value) { setState(() => _page = value); _load(); }
  Color _color(String status) => switch (status) {
    'pending' => const Color(0xFFAA7834), 'reviewing' => AppColors.blue,
    'resolved' => AppColors.green, 'dismissed' => AppColors.muted, _ => AppColors.muted,
  };
  String _date(DateTime? date) {
    if (date == null) return 'Không xác định';
    final d = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  Widget _card(MyReport report) {
    final color = _color(report.status);
    return Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(13)), child: Icon(Icons.flag_outlined, color: color)),
        const SizedBox(width: 12),
        Expanded(child: Text('Báo cáo ${report.typeLabel.toLowerCase()}', style: const TextStyle(color: AppColors.navy, fontSize: 17, fontWeight: FontWeight.w800))),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7), decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(20)), child: Text(report.statusLabel, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12))),
        Text('Đã gửi: ${_date(report.createdAt)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      ]),
      const Divider(height: 26, color: AppColors.border),
      Text(report.reasonLabel, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      SelectableText(report.description, style: const TextStyle(color: AppColors.muted, height: 1.6)),
      if (report.adminNote.trim().isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.lightBlue, borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Phản hồi từ Admin', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800)), const SizedBox(height: 7), SelectableText(report.adminNote)])),
      ],
      const SizedBox(height: 12),
      SelectableText('Mã báo cáo: ${report.id}', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
    ]));
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(onRefresh: _load, child: ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: RecruiterPageLayout.isWide(context)
        ? const EdgeInsets.only(bottom: 30)
        : const EdgeInsets.fromLTRB(18, 23, 18, 30),
    children: [
    RecruiterPageLayout(
      banner: RecruiterPageBanner(title: 'Báo cáo của tôi', subtitle: 'Theo dõi các phản ánh đã gửi và kết quả xác minh từ quản trị viên.', imagePath: SalioAssets.recruiterReports, actions: [OutlinedButton.icon(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Làm mới'), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)))]),
      children: [
      Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(_loading || _error != null ? 'Lịch sử báo cáo' : '$_total báo cáo phù hợp', style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 18))), DropdownButton<int>(value: _limit, items: [for (final n in [5, 10, 20]) DropdownMenuItem(value: n, child: Text('$n / trang'))], onChanged: _loading ? null : (value) { if (value == null || value == _limit) return; setState(() { _limit = value; _page = 1; }); _load(); })]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final item in _statuses.entries) ChoiceChip(label: Text(item.value), selected: item.key == _status, onSelected: (_) { if (item.key == _status) return; setState(() { _status = item.key; _page = 1; }); _load(); })]),
      ])),
      const SizedBox(height: 16),
      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(35), child: CircularProgressIndicator()))
      else if (_error != null) Column(children: [Text(_error!), TextButton(onPressed: _load, child: const Text('Thử lại'))])
      else if (_reports.isEmpty) Container(width: double.infinity, padding: const EdgeInsets.all(36), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: const Column(children: [Icon(Icons.inbox_outlined, size: 46, color: AppColors.muted), SizedBox(height: 10), Text('Chưa có báo cáo phù hợp.')]))
      else for (final report in _reports) _card(report),
      if (!_loading && _error == null) Row(mainAxisAlignment: MainAxisAlignment.center, children: [IconButton(tooltip: 'Trang trước', onPressed: _page > 1 ? () => _changePage(_page - 1) : null, icon: const Icon(Icons.chevron_left_rounded)), Text('Trang $_page / $_pages'), IconButton(tooltip: 'Trang sau', onPressed: _page < _pages ? () => _changePage(_page + 1) : null, icon: const Icon(Icons.chevron_right_rounded))]),
      ],
    ),
  ]));
}
