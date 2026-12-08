import 'package:flutter/material.dart';

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/company_logo.dart';
import '../data/job_model.dart';
import '../data/saved_jobs_controller.dart';
import 'saved_job_button.dart';
import '../../shared/widgets/job_cover.dart';

/// Cùng một lưới responsive cho Khám phá và hồ sơ công ty.
class _ResponsiveJobGrid extends StatelessWidget {
  final int count;
  final Widget Function(int) item;

  const _ResponsiveJobGrid({required this.count, required this.item});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final cols = scale > 1.5 ? 1 : box.maxWidth >= 780 ? 3 : box.maxWidth >= 320 ? 2 : 1;
      const gap = 12.0;
      final width = ((box.maxWidth - (cols - 1) * gap) / cols).floorToDouble();
      // Wrap để card tự cao theo nội dung, không ép thành hình vuông.
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < count; i++)
            SizedBox(width: width, child: item(i)),
        ],
      );
    },
  );
}

class JobGrid extends StatelessWidget {
  final List<JobModel> jobs;
  final ValueChanged<JobModel> onOpen;

  final SavedJobsController? savedJobs;

  const JobGrid({super.key, required this.jobs, required this.onOpen, this.savedJobs});

  @override
  Widget build(BuildContext context) => _ResponsiveJobGrid(
    count: jobs.length,
    item: (i) => JobGridCard(
      key: ValueKey(jobs[i].id), job: jobs[i], onTap: () => onOpen(jobs[i]), savedJobs: savedJobs,
    ),
  );
}

/// Dữ liệu rút gọn từ API hồ sơ công ty, không phụ thuộc constructor JobModel.
class CompanyJobGrid extends StatelessWidget {
  final List<Map> jobs;
  final String companyName;
  final String logoUrl;
  final ValueChanged<String>? onOpen;
  final SavedJobsController? savedJobs;

  const CompanyJobGrid({super.key, required this.jobs, required this.companyName,
    required this.logoUrl, this.onOpen, this.savedJobs});

  static String _employment(dynamic value) => switch (value?.toString()) {
    'full_time' => 'Toàn thời gian',
    'part_time' => 'Bán thời gian',
    'internship' => 'Thực tập',
    'contract' => 'Hợp đồng',
    _ => 'Chưa cập nhật',
  };

  static String _deadline(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Chưa cập nhật';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  static String _money(num n) {
    if (n >= 1000000) {
      final millions = (n / 1000000).toStringAsFixed(2)
          .replaceFirst(RegExp(r'\.?0+$'), '');
      return '$millions triệu';
    }
    return '${n.toInt()} đ';
  }

  static String _salary(Map job) {
    if (job['salaryNegotiable'] == true) return 'Thỏa thuận';
    final min = num.tryParse('${job['salaryMin']}');
    final max = num.tryParse('${job['salaryMax']}');
    if (min != null && max != null) {
      return min == max ? _money(min) : '${_money(min)} – ${_money(max)}';
    }
    if (min != null) return 'Từ ${_money(min)}';
    if (max != null) return 'Đến ${_money(max)}';
    return 'Chưa công bố lương';
  }

  @override
  Widget build(BuildContext context) => _ResponsiveJobGrid(
    count: jobs.length,
    item: (i) {
      final job = jobs[i];
      final id = job['id']?.toString() ?? '';
      return _JobTile(
        key: ValueKey(id),
        jobId: id,
        coverRevision: job,
        savedJobs: savedJobs,
        title: job['title']?.toString() ?? 'Tin tuyển dụng',
        company: companyName,
        logoUrl: logoUrl,
        salary: _salary(job),
        location: job['location']?.toString() ?? '',
        employment: _employment(job['employmentType']),
        deadline: _deadline(job['applicationDeadline']),
        onTap: id.isEmpty || onOpen == null ? null : () => onOpen!(id),
      );
    },
  );
}

class JobGridCard extends StatelessWidget {
  final JobModel job;
  final VoidCallback onTap;

  final SavedJobsController? savedJobs;

  const JobGridCard({super.key, required this.job, required this.onTap, this.savedJobs});

  @override
  Widget build(BuildContext context) => _JobTile(
    jobId: job.id,
    coverRevision: job,
    savedJobs: savedJobs,
    title: job.title,
    company: job.companyName,
    logoUrl: ApiConfig.uri('/api/company-media/public/job-logo/${Uri.encodeComponent(job.id)}').toString(),
    salary: job.salaryLabel,
    location: job.location,
    employment: job.employmentLabel,
    deadline: job.deadlineLabel,
    onTap: onTap,
  );
}

/// Một mẫu card dùng chung. Chia riêng tiêu đề, lương, thông tin và hành động.
class _JobTile extends StatefulWidget {
  final String title, company, logoUrl, salary, location, employment, deadline;
  final VoidCallback? onTap;
  final String jobId;
  final Object? coverRevision;
  final SavedJobsController? savedJobs;

  const _JobTile({super.key, required this.jobId, this.coverRevision, this.savedJobs, required this.title, required this.company,
    required this.logoUrl, required this.salary, required this.location,
    required this.employment, required this.deadline, this.onTap});

  @override
  State<_JobTile> createState() => _JobTileState();
}

class _JobTileState extends State<_JobTile> {
  bool _hover = false;

  Widget _line(String text, {double size = 12, int lines = 1,
    Color color = AppColors.muted, FontWeight weight = FontWeight.w500}) {
    final value = text.trim().isEmpty ? 'Chưa cập nhật' : text;
    return Tooltip(message: value, child: Text(value,
      maxLines: lines, overflow: TextOverflow.ellipsis,
      style: TextStyle(color: color, fontSize: size, fontWeight: weight, height: 1.35),
    ));
  }

  Widget _meta(IconData icon, String value, {double size = 12}) => Row(
    children: [
      Icon(icon, size: 15, color: AppColors.muted),
      const SizedBox(width: 6),
      Expanded(child: _line(value, size: size)),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 260;
      final veryNarrow = box.maxWidth < 190;
      final sideBySide = box.maxWidth >= 330 && MediaQuery.textScalerOf(context).scale(14) <= 17;
      final titleSize = compact ? 14.0 : 16.0;
      final titleHeight = MediaQuery.textScalerOf(context).scale(titleSize) * 2 * 1.35;
      final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: titleHeight, child: Align(alignment: Alignment.centerLeft,
          child: _line(widget.title, size: titleSize, lines: 2, color: AppColors.navy, weight: FontWeight.w800))),
        const SizedBox(height: 3),
        _line(widget.company, size: compact ? 11 : 12),
      ]);
      final logo = CompanyLogo(url: widget.logoUrl, size: compact ? 38 : 48, radius: compact ? 10 : 12);
      final saveButton = widget.savedJobs == null ? null : SavedJobButton(controller: widget.savedJobs!, jobId: widget.jobId);
      return MouseRegion(
        cursor: widget.onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _hover && widget.onTap != null ? AppColors.blue : AppColors.border),
            boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: _hover ? .10 : .035),
              blurRadius: _hover ? 16 : 7, offset: const Offset(0, 4))]),
          child: Material(color: Colors.transparent, clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(onTap: widget.onTap, child: Padding(
              padding: EdgeInsets.all(compact ? 11 : 15),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                JobCover(jobId: widget.jobId, revision: widget.coverRevision, height: compact ? 76 : 96),
                if (veryNarrow || (saveButton != null && compact)) ...[
                  Row(children: [logo, const Spacer(), if (saveButton != null) saveButton else const Icon(Icons.arrow_outward_rounded, size: 16, color: AppColors.blue)]),
                  const SizedBox(height: 9), heading,
                ] else Row(crossAxisAlignment: CrossAxisAlignment.center, children: [logo, const SizedBox(width: 11), Expanded(child: heading), if (saveButton != null) saveButton]),
                const SizedBox(height: 12),
                // Mức lương tách riêng bằng nền xanh nhẹ.
                Container(width: double.infinity, padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 11, vertical: 9),
                  decoration: BoxDecoration(color: const Color(0xFFEAF7F2), borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [const Icon(Icons.payments_outlined, size: 17, color: AppColors.green),
                    const SizedBox(width: 7), Expanded(child: _line(widget.salary, size: compact ? 13 : 15,
                      color: AppColors.green, weight: FontWeight.w800))])),
                const SizedBox(height: 12),
                if (sideBySide) Row(children: [
                  Expanded(child: _meta(Icons.location_on_outlined, widget.location)),
                  const SizedBox(width: 10),
                  Expanded(child: _meta(Icons.work_outline_rounded, widget.employment)),
                ]) else ...[
                  _meta(Icons.location_on_outlined, widget.location, size: compact ? 11 : 12),
                  const SizedBox(height: 7),
                  _meta(Icons.work_outline_rounded, widget.employment, size: compact ? 11 : 12),
                ],
                const SizedBox(height: 11),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 11),
                if (sideBySide) Row(children: [
                  Expanded(child: _meta(Icons.event_outlined, 'Hạn: ${widget.deadline}', size: 11)),
                  if (widget.onTap != null) ...[const SizedBox(width: 8), _detailLink()],
                ]) else ...[
                  _meta(Icons.event_outlined, 'Hạn: ${widget.deadline}', size: compact ? 11 : 12),
                  if (widget.onTap != null) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerRight, child: _detailLink())],
                ],
              ]),
            )),
          ),
        ),
      );
    },
  );

  Widget _detailLink() => Row(mainAxisSize: MainAxisSize.min, children: [
    Text('Xem chi tiết', style: const TextStyle(color: AppColors.blue, fontSize: 12, fontWeight: FontWeight.w700)),
    const SizedBox(width: 5),
    const Icon(Icons.arrow_forward_rounded, color: AppColors.blue, size: 15),
  ]);
}
