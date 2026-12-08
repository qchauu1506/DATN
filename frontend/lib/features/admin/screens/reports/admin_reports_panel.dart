import 'package:flutter/material.dart';

import '../../data/admin_reports_api.dart';
import 'admin_report_detail_screen.dart';

class AdminReportsPanel extends StatefulWidget {
  final String accessToken;

  const AdminReportsPanel({
    super.key,
    required this.accessToken,
  });

  @override
  State<AdminReportsPanel> createState() => _AdminReportsPanelState();
}

class _AdminReportsPanelState extends State<AdminReportsPanel> {
  static const _purple = Color(0xFF7566C6);
  static const _navy = Color(0xFF24365A);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);
  static const _background = Color(0xFFF5F8FE);

  late final AdminReportsApi _api;
  List<AdminViolationReport> _reports = [];
  String _status = '';
  String _targetType = '';
  int _page = 1;
  int _limit = 10;
  int _total = 0;
  int _totalPages = 1;
  int _requestVersion = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _api = AdminReportsApi(widget.accessToken);
    _load();
  }

  Future<void> _load() async {
    final request = ++_requestVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.getReports(
        page: _page,
        limit: _limit,
        status: _status,
        targetType: _targetType,
      );
      if (!mounted || request != _requestVersion) return;
      setState(() {
        _reports = result.reports;
        _total = result.total;
        _totalPages = result.totalPages;
        _page = result.page;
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

  void _onStatus(String? value) {
    setState(() {
      _status = value ?? '';
      _page = 1;
    });
    _load();
  }

  void _onType(String? value) {
    setState(() {
      _targetType = value ?? '';
      _page = 1;
    });
    _load();
  }

  Future<void> _open(AdminViolationReport report) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminReportDetailScreen(
          accessToken: widget.accessToken,
          reportId: report.id,
        ),
      ),
    );
    if (mounted && changed == true) await _load();
  }

  String _date(DateTime? value) {
    if (value == null) return '—';
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  Color _statusColor(String value) => switch (value) {
        'pending' => const Color(0xFFE18D36),
        'reviewing' => const Color(0xFF4B81D3),
        'resolved' => const Color(0xFF27866D),
        'dismissed' => const Color(0xFF8B90A2),
        _ => _muted,
      };

  Widget _chip(AdminViolationReport report) {
    final color = _statusColor(report.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        report.statusLabel,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF353A78), Color(0xFF7367BB)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 53,
            height: 53,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.flag_outlined, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Báo cáo vi phạm', style: TextStyle(
                  color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800,
                )),
                SizedBox(height: 6),
                Text('Tiếp nhận, xác minh và xử lý báo cáo từ người dùng.',
                  style: TextStyle(color: Color(0xFFE6E6FF), height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final statuses = <String, String>{
      '': 'Tất cả trạng thái',
      'pending': 'Chờ xử lý',
      'reviewing': 'Đang xem xét',
      'resolved': 'Đã giải quyết',
      'dismissed': 'Đã bác bỏ',
    };
    final types = <String, String>{
      '': 'Tất cả đối tượng',
      'job': 'Tin tuyển dụng',
      'company': 'Công ty',
      'candidate': 'Ứng viên',
      'company_review': 'Đánh giá công ty',
    };

    Widget field(String title, String value, Map<String, String> choices,
        ValueChanged<String?> changed) {
      return DropdownButtonFormField<String>(
        key: ValueKey('$title:$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: title,
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        ),
        items: choices.entries.map((entry) => DropdownMenuItem<String>(
          value: entry.key,
          child: Text(entry.value, overflow: TextOverflow.ellipsis),
        )).toList(),
        onChanged: _loading ? null : changed,
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: LayoutBuilder(builder: (context, layout) {
        final statusField = field('Trạng thái', _status, statuses, _onStatus);
        final typeField = field('Đối tượng báo cáo', _targetType, types, _onType);
        if (layout.maxWidth < 650) {
          return Column(children: [
            statusField,
            const SizedBox(height: 12),
            typeField,
          ]);
        }
        return Row(children: [
          Expanded(child: statusField),
          const SizedBox(width: 14),
          Expanded(child: typeField),
        ]);
      }),
    );
  }

  Widget _table() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            showCheckboxColumn: false,
            columnSpacing: 25,
            horizontalMargin: 20,
            headingRowHeight: 54,
            dataRowMinHeight: 64,
            dataRowMaxHeight: 78,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF0F2FC)),
            columns: const [
              DataColumn(label: Text('Đối tượng báo cáo')),
              DataColumn(label: Text('Lý do')),
              DataColumn(label: Text('Trạng thái')),
              DataColumn(label: Text('Ngày gửi')),
              DataColumn(label: Text('Thao tác')),
            ],
            rows: _reports.map((report) {
              return DataRow(
                key: ValueKey('report-${report.id}'),
                onSelectChanged: (_) => _open(report),
                cells: [
                  DataCell(SizedBox(
                    width: 210,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(report.typeLabel, style: const TextStyle(
                          fontWeight: FontWeight.w800, color: _navy,
                        )),
                        Text(report.targetName.isEmpty
                            ? 'Mở chi tiết để xem đối tượng' : report.targetName,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 12)),
                      ],
                    ),
                  )),
                  DataCell(SizedBox(
                    width: 180,
                    child: Text(report.reasonLabel, maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  )),
                  DataCell(_chip(report)),
                  DataCell(Text(_date(report.createdAt),
                    style: const TextStyle(color: _muted))),
                  DataCell(TextButton.icon(
                    onPressed: () => _open(report),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Xem chi tiết'),
                  )),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _pagination() {
    final start = _total == 0 ? 0 : (_page - 1) * _limit + 1;
    final end = (_page * _limit > _total) ? _total : _page * _limit;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 5,
      children: [
        Text('$start–$end / $_total', style: const TextStyle(color: _muted)),
        IconButton(
          tooltip: 'Trang trước',
          onPressed: _loading || _page <= 1 ? null : () {
            setState(() => _page--);
            _load();
          },
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text('Trang $_page/$_totalPages', style: const TextStyle(
          color: _navy, fontWeight: FontWeight.w700,
        )),
        IconButton(
          tooltip: 'Trang tiếp',
          onPressed: _loading || _page >= _totalPages ? null : () {
            setState(() => _page++);
            _load();
          },
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _background,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(),
                  const SizedBox(height: 18),
                  _filters(),
                  const SizedBox(height: 17),
                  Row(children: [
                    Expanded(child: Text('Tìm thấy $_total báo cáo', style:
                      const TextStyle(color: _navy, fontWeight: FontWeight.w800,
                        fontSize: 17))),
                    IconButton(
                      tooltip: 'Làm mới',
                      onPressed: _loading ? null : _load,
                      icon: const Icon(Icons.refresh_rounded, color: _purple),
                    ),
                  ]),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Hiển thị', style: TextStyle(color: _muted)),
                      const SizedBox(width: 9),
                      DropdownButton<int>(
                        value: _limit,
                        items: const [5, 10, 20, 30]
                            .map((n) => DropdownMenuItem<int>(
                                  value: n, child: Text('$n dòng'),
                                ))
                            .toList(),
                        onChanged: _loading ? null : (value) {
                          if (value == null) return;
                          setState(() { _limit = value; _page = 1; });
                          _load();
                        },
                      ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(35),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        Text(_error!, textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFB95365))),
                        const SizedBox(height: 10),
                        OutlinedButton(onPressed: _load,
                          child: const Text('Thử lại')),
                      ]),
                    )
                  else if (_reports.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(color: Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                      child: const Column(children: [
                        Icon(Icons.inbox_outlined, size: 42, color: _purple),
                        SizedBox(height: 12),
                        Text('Chưa có báo cáo trong bộ lọc này.'),
                      ]),
                    )
                  else
                    _table(),
                  if (!_loading && _error == null) ...[
                    const SizedBox(height: 12),
                    _pagination(),
                  ],
                  const SizedBox(height: 25),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}
