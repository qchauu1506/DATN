import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../shared/reports/user_report_api.dart';

/// Nội dung nhúng trong trang cá nhân; dùng API lịch sử báo cáo cũ.
class CandidateMyReportsPanel extends StatefulWidget {
  final String accessToken;
  const CandidateMyReportsPanel({super.key, required this.accessToken});

  @override
  State<CandidateMyReportsPanel> createState() => _CandidateMyReportsPanelState();
}

class _CandidateMyReportsPanelState extends State<CandidateMyReportsPanel> {
  late Future<MyReportPage> _future;
  int _page = 1;

  Future<MyReportPage> _load() => UserReportApi(accessToken: widget.accessToken, role: 'candidate').getMine(page: _page, limit: 10);

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant CandidateMyReportsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accessToken != widget.accessToken) {
      _page = 1;
      _future = _load();
    }
  }

  void _reload([int page = 1]) => setState(() { _page = page; _future = _load(); });

  Color _statusColor(String status) => switch (status) {
    'resolved' => AppColors.green,
    'dismissed' => const Color(0xFFB65B65),
    'reviewing' => AppColors.blue,
    _ => const Color(0xFFB27B27),
  };

  String _date(DateTime? value) {
    if (value == null) return 'Chưa cập nhật';
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  Widget _card(MyReport report) {
    final color = _statusColor(report.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: AppColors.lightBlue, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.flag_outlined, color: AppColors.blue)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(report.typeLabel, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 5), Text('Ngày gửi: ${_date(report.createdAt)}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ])),
        ]),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(9)), child: Text(report.statusLabel, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        Text(report.reasonLabel, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SelectableText(report.description, style: const TextStyle(color: AppColors.muted, height: 1.6)),
        const SizedBox(height: 8),
        Text('Mã báo cáo: ${report.id}', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
        if (report.adminNote.isNotEmpty) ...[
          const Divider(height: 24),
          const Text('Phản hồi của Admin', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          SelectableText(report.adminNote),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Container(width: double.infinity, padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.lightBlue, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        const Icon(Icons.flag_rounded, color: AppColors.blue, size: 32), const SizedBox(width: 14),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Báo cáo của tôi', style: TextStyle(color: AppColors.navy, fontSize: 21, fontWeight: FontWeight.w800)),
          SizedBox(height: 6), Text('Theo dõi những phản ánh đã gửi tới quản trị viên.', style: TextStyle(color: AppColors.muted)),
        ])),
        IconButton(tooltip: 'Làm mới báo cáo', onPressed: () => _reload(_page), icon: const Icon(Icons.refresh_rounded, color: AppColors.blue)),
      ])),
    const SizedBox(height: 20),
    FutureBuilder<MyReportPage>(future: _future, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()));
      if (snap.hasError || !snap.hasData) return Column(children: [Text(snap.error?.toString() ?? 'Không tải được báo cáo.'), const SizedBox(height: 10), OutlinedButton(onPressed: () => _reload(_page), child: const Text('Thử lại'))]);
      final data = snap.data!;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${data.total} báo cáo', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 12),
        if (data.reports.isEmpty) Container(width: double.infinity, padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: const Column(children: [Icon(Icons.inbox_outlined, color: AppColors.muted, size: 42), SizedBox(height: 10), Text('Chưa có báo cáo trong trang này.', textAlign: TextAlign.center)])),
        for (final report in data.reports) _card(report),
        if (data.totalPages > 1 || _page > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Trang trước', onPressed: _page > 1 ? () => _reload(_page - 1) : null, icon: const Icon(Icons.chevron_left)),
          Text('Trang $_page/${data.totalPages < 1 ? 1 : data.totalPages}'),
          IconButton(tooltip: 'Trang sau', onPressed: _page < data.totalPages ? () => _reload(_page + 1) : null, icon: const Icon(Icons.chevron_right)),
        ]),
      ]);
    }),
  ]);
}
