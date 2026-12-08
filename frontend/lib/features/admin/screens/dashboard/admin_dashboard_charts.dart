import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/admin_dashboard_api.dart';

class AdminDashboardChartsPanel extends StatelessWidget {
  final AdminDashboardCharts data;
  const AdminDashboardChartsPanel({super.key, required this.data});

  static const _navy = Color(0xFF223852);
  static const _muted = Color(0xFF75849A);
  static const _blue = Color(0xFF7385CC);
  static const _green = Color(0xFF249986);
  static const _purple = Color(0xFF9872C4);
  static const _amber = Color(0xFFD49B45);
  static const _gray = Color(0xFF9BA9BE);

  List<_Slice> _groups(Map<String, int> values, List<_Slice> labels) {
    final known = labels.map((s) => _Slice(s.key, s.label, s.color, values[s.key] ?? 0)).toList();
    final keys = labels.map((s) => s.key).toSet();
    final other = values.entries.where((e) => !keys.contains(e.key)).fold<int>(0, (sum, e) => sum + e.value);
    if (other > 0) known.add(_Slice('other', 'Khác', _gray, other));
    return known;
  }

  Widget _panel(String title, String subtitle, Widget child) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFE2EAF4)),
      boxShadow: [BoxShadow(color: _navy.withValues(alpha: .035), blurRadius: 16, offset: const Offset(0, 5))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: _navy, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
      const SizedBox(height: 22), child,
    ]),
  );

  Widget _dot(Color color) => Container(width: 11, height: 11,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)));

  Widget _legend(String label, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
    _dot(color), const SizedBox(width: 7), Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
  ]);

  Widget _donut(List<_Slice> rows) {
    final total = rows.fold<int>(0, (sum, r) => sum + r.count);
    return Column(children: [
      Center(child: SizedBox.square(dimension: 176, child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(painter: _DonutPainter(rows, value)),
        )),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$total', style: const TextStyle(color: _navy, fontSize: 28, fontWeight: FontWeight.w800)),
          const Text('Tài khoản', style: TextStyle(color: _muted, fontSize: 12)),
        ]),
      ]))),
      const SizedBox(height: 20),
      for (final row in rows) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [
        _dot(row.color), const SizedBox(width: 8), Expanded(child: Text(row.label, style: const TextStyle(color: _navy, fontSize: 13))),
        Text('${row.count}', style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)),
        const SizedBox(width: 10), SizedBox(width: 55, child: Text(total == 0 ? '0%' : '${(row.count / total * 100).toStringAsFixed(1)}%', textAlign: TextAlign.end, style: const TextStyle(color: _muted, fontSize: 12))),
      ])),
      if (total == 0) const Text('Chưa có tài khoản.', style: TextStyle(color: _muted, fontSize: 12)),
    ]);
  }

  Widget _progress(List<_Slice> rows) {
    final total = rows.fold<int>(0, (sum, r) => sum + r.count);
    return Column(children: [
      for (final row in rows) Padding(padding: const EdgeInsets.only(bottom: 18), child: Column(children: [
        Row(children: [Expanded(child: Text(row.label, style: const TextStyle(color: _navy, fontSize: 13))), Text('${row.count}', style: const TextStyle(color: _navy, fontWeight: FontWeight.w700))]),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: total == 0 ? 0.0 : row.count / total), duration: const Duration(milliseconds: 600),
          builder: (context, value, _) => ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: value, minHeight: 9, backgroundColor: const Color(0xFFF0F3F8), color: row.color))),
      ])),
      if (total == 0) const Text('Chưa có dữ liệu trong nhóm này.', style: TextStyle(color: _muted, fontSize: 12)),
    ]);
  }

  Widget _bars() {
    final months = data.months;
    final peak = months.fold<int>(0, (p, m) => math.max(p, math.max(m.jobs, m.applications)));
    // Trục Y nguyên, có 4 khoảng đều nhau; không chia cho 0.
    final step = math.max(1, (peak / 4).ceil());
    final ceiling = step * 4;
    const plotHeight = 150.0;
    Widget bar(int value, Color color, String message) => Tooltip(
      message: message,
      child: Semantics(label: message, child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value / ceiling), duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (context, fraction, _) => Container(
          width: 19,
          height: plotHeight * fraction,
          decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(5))),
        ),
      )),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: math.max(440.0, constraints.maxWidth), child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(width: 55, height: plotHeight, child: Stack(clipBehavior: Clip.none, children: [
              for (int i = 0; i <= 4; i++) Positioned(top: plotHeight * i / 4 - 7, right: 8, child: Text('${ceiling - step * i}', style: const TextStyle(color: _muted, fontSize: 10))),
            ])),
            Expanded(child: SizedBox(height: plotHeight, child: Stack(children: [
              Positioned.fill(child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: List.generate(5, (_) => const Divider(height: 1, thickness: 1, color: Color(0xFFE8EDF5))))),
              Positioned.fill(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final m in months) Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  bar(m.jobs, _blue, '${m.month}: ${m.jobs} tin tạo mới'), const SizedBox(width: 5),
                  bar(m.applications, _green, '${m.month}: ${m.applications} lượt ứng tuyển'),
                ])),
              ])),
            ]))),
          ]),
          const SizedBox(height: 12),
          Row(children: [const SizedBox(width: 55), for (final m in months) Expanded(child: Text('${m.month.substring(5)}/${m.month.substring(2, 4)}', textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 11)))]),
          const SizedBox(height: 12),
          // Số liệu trực tiếp cho thiết bị cảm ứng, kể cả cột có giá trị 0.
          Row(children: [const SizedBox(width: 55), for (final m in months) Expanded(child: Column(children: [Text('${m.jobs}', style: const TextStyle(color: _blue, fontWeight: FontWeight.w700, fontSize: 12)), Text('${m.applications}', style: const TextStyle(color: _green, fontWeight: FontWeight.w700, fontSize: 12))]))]),
        ])),
      )),
      const SizedBox(height: 16),
      Wrap(spacing: 18, runSpacing: 8, children: [_legend('Tin tạo mới', _blue), _legend('Lượt ứng tuyển', _green)]),
      const SizedBox(height: 8),
      const Text('Tháng hiện tại tính đến thời điểm tải dữ liệu. Tin tạo mới gồm cả bản nháp; không phải số tin xuất bản trong tháng.', style: TextStyle(color: _muted, fontSize: 12, height: 1.5)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final roles = _groups(data.accountsByRole, const [
      _Slice('candidate', 'Ứng viên', _blue, 0), _Slice('recruiter', 'Nhà tuyển dụng', _purple, 0), _Slice('admin', 'Quản trị viên', _amber, 0),
    ]);
    final jobs = _groups(data.jobsByStatus, const [
      _Slice('published', 'Đã xuất bản', _green, 0), _Slice('draft', 'Bản nháp', _blue, 0), _Slice('closed', 'Đã đóng', _gray, 0),
    ]);
    final reports = _groups(data.reportsByStatus, const [
      _Slice('pending', 'Chờ xử lý', _amber, 0), _Slice('reviewing', 'Đang xem xét', _blue, 0), _Slice('resolved', 'Đã giải quyết', _green, 0), _Slice('dismissed', 'Đã bác bỏ', _gray, 0),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel('Hoạt động tuyển dụng', '6 tháng gần nhất · Giờ Việt Nam', _bars()),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, constraints) {
        final cols = constraints.maxWidth >= 980 ? 3 : constraints.maxWidth >= 650 ? 2 : 1;
        final width = (constraints.maxWidth - (cols - 1) * 16) / cols;
        return Wrap(spacing: 16, runSpacing: 16, children: [
          SizedBox(width: width, child: _panel('Cơ cấu tài khoản', 'Tất cả tài khoản theo vai trò', _donut(roles))),
          SizedBox(width: width, child: _panel('Trạng thái tin đăng', 'Theo trạng thái lưu trong hệ thống', _progress(jobs))),
          SizedBox(width: width, child: _panel('Tình hình báo cáo', 'Bao gồm báo cáo đánh giá công ty', _progress(reports))),
        ]);
      }),
    ]);
  }
}

class _Slice {
  final String key, label;
  final Color color;
  final int count;
  const _Slice(this.key, this.label, this.color, this.count);
}

class _DonutPainter extends CustomPainter {
  final List<_Slice> slices;
  final double progress;
  const _DonutPainter(this.slices, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 23.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..isAntiAlias = true;
    canvas.drawCircle(center, radius, paint..color = const Color(0xFFF0F3F8));
    final total = slices.fold<int>(0, (sum, s) => sum + s.count);
    if (total == 0) return;
    double angle = -math.pi / 2;
    for (final s in slices) {
      if (s.count == 0) continue;
      final sweep = 2 * math.pi * s.count / total;
      canvas.drawArc(rect, angle, sweep * progress, false, paint..color = s.color);
      angle += sweep;
    }
  }
  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => oldDelegate.slices != slices || oldDelegate.progress != progress;
}
