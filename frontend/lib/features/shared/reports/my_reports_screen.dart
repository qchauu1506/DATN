import 'package:flutter/material.dart';

import 'user_report_api.dart';

/// Mở từ màn hình Tài khoản của Candidate/Recruiter.
class MyReportsScreen extends StatefulWidget {
  final String accessToken;
  final String role;

  const MyReportsScreen({
    super.key,
    required this.accessToken,
    required this.role,
  });

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  late final UserReportApi _api;
  List<MyReport> _reports = [];
  int _page = 1;
  int _limit = 10;
  int _total = 0;
  int _totalPages = 1;
  int _version = 0;
  String _status = '';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _api = UserReportApi(accessToken: widget.accessToken, role: widget.role);
    _load();
  }

  Future<void> _load() async {
    final current = ++_version;
    setState(() { _loading = true; _error = null; });
    try {
      final result = await _api.getMine(page: _page, limit: _limit);
      if (!mounted || current != _version) return;
      setState(() {
        _reports = result.reports;
        _total = result.total;
        _totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      });
    } catch (error) {
      if (mounted && current == _version) setState(() => _error = error.toString());
    } finally {
      if (mounted && current == _version) setState(() => _loading = false);
    }
  }

  String _date(DateTime? date) {
    if (date == null) return 'Không xác định';
    final d = date.toLocal();
    String n(int value) => '$value'.padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)}/${d.year} · ${n(d.hour)}:${n(d.minute)}';
  }

  Color _statusColor(String status) => switch (status) {
    'pending' => const Color(0xFFAA7834),
    'reviewing' => const Color(0xFF457CB5),
    'resolved' => const Color(0xFF26866A),
    'dismissed' => const Color(0xFF798395),
    _ => _muted,
  };

  Widget _reportCard(MyReport report) {
    final color = _statusColor(report.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE1EAF4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_outlined, color: Color(0xFFB65368)),
          const SizedBox(width: 9),
          Expanded(child: Text(report.typeLabel,
              style: const TextStyle(color: _navy,
                  fontSize: 16, fontWeight: FontWeight.w800))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(20)),
            child: Text(report.statusLabel,
                style: TextStyle(fontSize: 12, color: color,
                    fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 12),
        Text(report.reasonLabel, style: const TextStyle(
            color: _navy, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(report.description, style: const TextStyle(
            color: _muted, height: 1.5)),
        const SizedBox(height: 10),
        Text('Đã gửi: ${_date(report.createdAt)}',
            style: const TextStyle(color: _muted, fontSize: 12)),
        if (report.adminNote.trim().isNotEmpty) ...[
          const Divider(height: 24),
          const Text('Phản hồi từ Admin',
              style: TextStyle(color: _navy, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(report.adminNote, style: const TextStyle(color: _muted)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _status.isEmpty
        ? _reports
        : _reports.where((item) => item.status == _status).toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FD),
      appBar: AppBar(title: const Text('Báo cáo của tôi'), actions: [
        IconButton(tooltip: 'Làm mới', onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(18), children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Theo dõi phản ánh đã gửi',
                  style: TextStyle(fontSize: 23, color: _navy,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              const Text('Các quyết định chỉ được đưa ra sau khi Admin xác minh.',
                  style: TextStyle(color: _muted)),
              const SizedBox(height: 18),
              Wrap(spacing: 12, runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center, children: [
                DropdownButton<String>(
                  value: _status,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Tất cả trạng thái')),
                    DropdownMenuItem(value: 'pending', child: Text('Chờ xử lý')),
                    DropdownMenuItem(value: 'reviewing', child: Text('Đang xem xét')),
                    DropdownMenuItem(value: 'resolved', child: Text('Đã giải quyết')),
                    DropdownMenuItem(value: 'dismissed', child: Text('Đã bác bỏ')),
                  ],
                  onChanged: (value) => setState(() => _status = value ?? ''),
                ),
                DropdownButton<int>(
                  value: _limit,
                  items: const [5, 10, 20].map((n) => DropdownMenuItem<int>(
                    value: n, child: Text('$n báo cáo/trang'),
                  )).toList(),
                  onChanged: (value) {
                    if (value == null || value == _limit) return;
                    setState(() { _limit = value; _page = 1; });
                    _load();
                  },
                ),
              ]),
              const SizedBox(height: 13),
              if (_loading) const Padding(
                padding: EdgeInsets.all(35),
                child: Center(child: CircularProgressIndicator()),
              ) else if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: Color(0xFFC35464))),
                TextButton(onPressed: _load, child: const Text('Thử lại')),
              ] else if (visible.isEmpty) const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: Text('Chưa có báo cáo phù hợp.')),
              ) else for (final item in visible) _reportCard(item),
              if (!_loading && _error == null) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Tổng $_total báo cáo',
                        style: const TextStyle(color: _muted)),
                    IconButton(
                      onPressed: _page <= 1 ? null : () {
                        setState(() => _page--); _load();
                      }, icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Text('Trang $_page/$_totalPages',
                        style: const TextStyle(color: _navy,
                            fontWeight: FontWeight.w700)),
                    IconButton(
                      onPressed: _page >= _totalPages ? null : () {
                        setState(() => _page++); _load();
                      }, icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ],
            ]),
          )),
        ]),
      ),
    );
  }
}
