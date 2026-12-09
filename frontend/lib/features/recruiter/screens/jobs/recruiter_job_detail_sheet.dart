import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/recruiter_job_model.dart';
import '../../widgets/recruiter_page_banner.dart';

/// Chi tiết tin của Recruiter – chỉ thay giao diện, không thay API.
class RecruiterJobDetailSheet extends StatelessWidget {
  final RecruiterJob job;
  final String? accessToken;

  const RecruiterJobDetailSheet({
    super.key,
    required this.job,
    this.accessToken,
  });

  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE2EAF4);
  static const _blue = Color(0xFF4588DC);
  static const _surface = Color(0xFFF5F8FD);

  Color get _statusColor {
    switch (job.status) {
      case 'published':
        return const Color(0xFF20866C);
      case 'draft':
        return _blue;
      case 'closed':
        return const Color(0xFF7D8497);
      default:
        return const Color(0xFF785FC8);
    }
  }

  String _money(double value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
      out.write(digits[i]);
    }
    return out.toString();
  }

  String get _salary {
    if (job.salaryNegotiable) return 'Thỏa thuận';
    final min = job.salaryMin;
    final max = job.salaryMax;
    if (min == null && max == null) return 'Chưa cập nhật';
    if (min != null && max != null) {
      return '${_money(min)} – ${_money(max)}';
    }
    if (min != null) return 'Từ ${_money(min)}';
    return 'Tối đa ${_money(max!)}';
  }

  String _workplaceLabel(String value) {
    const labels = {
      'onsite': 'Tại văn phòng',
      'hybrid': 'Kết hợp',
      'remote': 'Làm việc từ xa',
    };
    return labels[value] ?? (value.isEmpty ? 'Chưa cập nhật' : value);
  }

  String _employmentLabel(String value) {
    const labels = {
      'full_time': 'Toàn thời gian',
      'part_time': 'Bán thời gian',
      'contract': 'Hợp đồng',
      'internship': 'Thực tập',
    };
    return labels[value] ?? (value.isEmpty ? 'Chưa cập nhật' : value);
  }

  String _experienceLabel(String value) {
    const labels = {
      'intern': 'Thực tập sinh',
      'fresher': 'Mới ra trường',
      'junior': 'Junior',
      'mid': 'Middle',
      'senior': 'Senior',
    };
    return labels[value] ?? (value.isEmpty ? 'Chưa cập nhật' : value);
  }

  String _date(DateTime? value) {
    if (value == null) return 'Chưa có dữ liệu';
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  Widget _pill(String text, Color foreground, Color background, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: foreground),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: foreground,
            fontSize: 12, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _metric({
    required IconData icon,
    required String caption,
    required String value,
    required double width,
  }) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 21, color: _blue),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(caption, style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 5),
            Text(value, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _navy, fontSize: 14,
                    fontWeight: FontWeight.w800, height: 1.4)),
          ],
        )),
      ]),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required String content,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: _blue, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(child: Text(title,
              style: const TextStyle(color: _navy, fontSize: 17,
                  fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 14),
        const Divider(height: 1, color: _border),
        const SizedBox(height: 14),
        SelectableText(
          content.trim().isEmpty ? 'Chưa cập nhật nội dung.' : content.trim(),
          style: const TextStyle(color: _navy, height: 1.75, fontSize: 14),
        ),
      ]),
    );
  }

  Widget _hero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF203653), Color(0xFF485DA1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SALIO  /  HỒ SƠ TUYỂN DỤNG',
            style: TextStyle(color: Color(0xFFC4D9FF), fontSize: 11,
                fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 14),
        Text(job.title.trim().isEmpty ? 'Tin tuyển dụng' : job.title,
          style: const TextStyle(color: Colors.white, fontSize: 25,
              fontWeight: FontWeight.w800, height: 1.3)),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.place_outlined, color: Color(0xFFE5EEFF), size: 18),
          const SizedBox(width: 5),
          Expanded(child: Text(job.location.isEmpty ? 'Chưa cập nhật địa điểm' : job.location,
              style: const TextStyle(color: Color(0xFFE5EEFF), height: 1.5))),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _pill(job.statusLabel, _statusColor, Colors.white, Icons.circle),
          if (job.isExpired)
            _pill('Đã hết hạn', const Color(0xFF8B5C17),
                const Color(0xFFFFE8C5), Icons.schedule_rounded),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.93,
        child: Container(
          color: _surface,
          child: Column(children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
              child: Row(children: [
                const Expanded(child: Text('Chi tiết tin tuyển dụng',
                    style: TextStyle(color: AppColors.navy,
                        fontSize: 19, fontWeight: FontWeight.w800))),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ]),
            ),
            const Divider(height: 1, color: _border),
            Expanded(child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  if (accessToken != null) RecruiterJobCover(jobId: job.id, accessToken: accessToken!, revision: job, height: 220),
                  _hero(),
                  const SizedBox(height: 16),
                  LayoutBuilder(builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final columns = w >= 750 ? 3 : (w >= 510 ? 2 : 1);
                    final itemWidth = (w - 12 * (columns - 1)) / columns;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      _metric(icon: Icons.payments_outlined, caption: 'Mức lương',
                          value: _salary, width: itemWidth),
                      _metric(icon: Icons.people_alt_outlined, caption: 'Số lượng tuyển',
                          value: '${job.hiringCount} người', width: itemWidth),
                      _metric(icon: Icons.event_outlined, caption: 'Hạn ứng tuyển',
                          value: job.deadlineText, width: itemWidth),
                      _metric(icon: Icons.work_outline, caption: 'Loại công việc',
                          value: _employmentLabel(job.employmentType), width: itemWidth),
                      _metric(icon: Icons.home_work_outlined, caption: 'Nơi làm việc',
                          value: _workplaceLabel(job.workplaceType), width: itemWidth),
                      _metric(icon: Icons.school_outlined, caption: 'Cấp độ kinh nghiệm',
                          value: _experienceLabel(job.experienceLevel), width: itemWidth),
                    ]);
                  }),
                  const SizedBox(height: 18),
                  _section(title: 'Mô tả công việc',
                      icon: Icons.description_outlined, content: job.description),
                  const SizedBox(height: 14),
                  _section(title: 'Yêu cầu ứng viên',
                      icon: Icons.fact_check_outlined, content: job.requirements),
                  const SizedBox(height: 14),
                  _section(title: 'Quyền lợi và phúc lợi',
                      icon: Icons.card_giftcard_outlined, content: job.benefits),
                  const SizedBox(height: 16),
                  Wrap(spacing: 16, runSpacing: 8, children: [
                    Text('Ngày tạo: ${_date(job.createdAt)}',
                        style: const TextStyle(color: _muted, fontSize: 12)),
                    Text('Mã tin: ${job.id}',
                        style: const TextStyle(color: _muted, fontSize: 12)),
                  ]),
                  const SizedBox(height: 25),
                ]),
              )),
            )),
          ]),
        ),
      ),
    );
  }
}
