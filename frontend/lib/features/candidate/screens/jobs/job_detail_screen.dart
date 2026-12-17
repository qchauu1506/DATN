import 'package:flutter/material.dart';
import '../../../../core/widgets/salio_banner.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/job_api.dart';
import '../../data/job_model.dart';
import '../../widgets/apply_job_sheet.dart';
import '../../data/saved_jobs_controller.dart';
import '../../widgets/saved_job_button.dart';
import 'candidate_company_detail_screen.dart';

import '../../../shared/ai/career_tools.dart';
import '../../../shared/ai/interview_screen.dart';

class JobDetailScreen extends StatefulWidget {
  final String jobId;
  final VoidCallback onBack;

  final AuthSession session;
  final VoidCallback onOpenCv;
  final bool canApply;
  final SavedJobsController? savedJobs;

  const JobDetailScreen({
    super.key,
    required this.jobId,
    required this.onBack,
    required this.session,
    required this.onOpenCv,
    this.canApply = true,
    this.savedJobs,
  });

  static Future<void> open(
    BuildContext context, {
    required String jobId,
    required AuthSession session,
    required bool canApply,
    required VoidCallback onOpenCv,
    SavedJobsController? savedJobs,
  }) async {
    final navigator = Navigator.of(context);
    final origin = ModalRoute.of(context);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (routeContext) => Scaffold(
          body: SafeArea(
            child: JobDetailScreen(
              jobId: jobId,
              session: session,
              canApply: canApply,
              savedJobs: canApply ? savedJobs : null,
              onBack: () => Navigator.of(routeContext).pop(),
              onOpenCv: () {
                if (origin != null && origin.isActive)
                  navigator.popUntil((route) => identical(route, origin));
                onOpenCv();
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  final JobApi _api = JobApi();

  late Future<JobModel> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant JobDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jobId != widget.jobId) _load();
  }

  void _load() {
    _future = _api.getJobDetail(widget.jobId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<JobModel>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 55,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Không tải được chi tiết công việc',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    snapshot.error.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 15),
                  FilledButton(
                    onPressed: () {
                      setState(_load);
                    },
                    child: const Text('Thử lại'),
                  ),
                  TextButton(
                    onPressed: widget.onBack,
                    child: const Text('Quay lại danh sách'),
                  ),
                ],
              ),
            ),
          );
        }

        final job = snapshot.data!;

        return _content(job);
      },
    );
  }

  Widget _content(JobModel job) {
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SalioContent(
            maxWidth: 1100,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Quay lại'),
              ),
            ),
          ),
          SalioContent(
            maxWidth: 1100,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: _header(job),
          ),
          SalioContent(
            maxWidth: 1100,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 780;

                final main = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _section(
                      'Giới thiệu công việc',
                      Icons.description_outlined,
                      job.description,
                    ),
                    const SizedBox(height: 15),
                    _section(
                      'Yêu cầu ứng viên',
                      Icons.fact_check_outlined,
                      job.requirements,
                    ),
                    const SizedBox(height: 15),
                    _section(
                      'Quyền lợi',
                      Icons.card_giftcard_rounded,
                      job.benefits,
                    ),
                  ],
                );

                final sidebar = _sidebar(job);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CandidateCompanyDetailScreen(
                                jobId: job.id,
                                candidateToken: widget.canApply
                                    ? widget.session.accessToken
                                    : null,
                                savedJobs: widget.canApply
                                    ? widget.savedJobs
                                    : null,
                                onOpenJob: (id) => JobDetailScreen.open(
                                  context,
                                  jobId: id,
                                  session: widget.session,
                                  canApply: widget.canApply,
                                  onOpenCv: widget.onOpenCv,
                                  savedJobs: widget.savedJobs,
                                ),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.apartment_rounded),
                          label: const Text('Xem hồ sơ công ty'),
                        ),
                        if (widget.canApply) ...[
                          OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => MatchingScreen(
                                    token: widget.session.accessToken,
                                    jobId: job.id,
                                    jobTitle: job.title,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Đánh giá độ phù hợp'),
                          ),

                          OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => InterviewScreen(
                                    token: widget.session.accessToken,
                                    jobId: job.id,
                                    jobTitle: job.title,
                                  ),
                                ),
                              );
                            },
                            child: const Text('Luyện tập phỏng vấn'),
                          ),
                        ],
                        if (widget.canApply && widget.savedJobs != null)
                          SavedJobButton(
                            controller: widget.savedJobs!,
                            jobId: job.id,
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: main),
                          const SizedBox(width: 20),
                          SizedBox(width: 290, child: sidebar),
                        ],
                      )
                    else ...[
                      sidebar,
                      const SizedBox(height: 15),
                      main,
                    ],
                    const SizedBox(height: 30),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Nền cố định theo màu cũ, không dùng ảnh bìa do Recruiter tải lên.
  Widget _header(JobModel job) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 195),
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 26),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF244F9D), Color(0xFF689EEA)],
        ),
        borderRadius: BorderRadius.circular(27),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SALIO · CƠ HỘI NGHỀ NGHIỆP',
              style: TextStyle(
                color: Color(0xFFDDEAFF),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              job.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              job.companyName,
              style: const TextStyle(color: Color(0xFFE5F0FF), fontSize: 15),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _headerTag(Icons.location_on_outlined, job.location),
                _headerTag(Icons.work_outline_rounded, job.employmentLabel),
                _headerTag(Icons.laptop_mac_rounded, job.workplaceLabel),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerTag(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, IconData icon, String content) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          SelectableText(
            content.trim().isEmpty
                ? 'Nhà tuyển dụng chưa cập nhật '
                      'nội dung này.'
                : content,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 14,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebar(JobModel job) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(23),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'THÔNG TIN TUYỂN DỤNG',
                style: TextStyle(
                  color: AppColors.blueDark,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 20),
              _fact(Icons.payments_outlined, 'Mức lương', job.salaryLabel),
              const SizedBox(height: 18),
              _fact(Icons.badge_outlined, 'Kinh nghiệm', job.experienceLabel),
              const SizedBox(height: 18),
              _fact(
                Icons.people_outline_rounded,
                'Số lượng tuyển',
                '${job.hiringCount} người',
              ),
              const SizedBox(height: 18),
              _fact(Icons.event_outlined, 'Hạn ứng tuyển', job.deadlineLabel),
              const SizedBox(height: 23),
              if (widget.canApply)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final result =
                          await showModalBottomSheet<ApplySheetResult>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            backgroundColor: Colors.transparent,
                            isDismissible: false,
                            enableDrag: false,
                            builder: (sheetContext) {
                              return ApplyJobSheet(
                                job: job,
                                accessToken: widget.session.accessToken,
                                onOpenCv: widget.onOpenCv,
                                fallbackName: widget.session.fullName,
                                fallbackEmail: widget.session.email,
                              );
                            },
                          );

                      if (!mounted) return;

                      if (result != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF258F75),
                            content: Text(result.message),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Ứng tuyển ngay'),
                  ),
                )
              else
                const Text(
                  'Chế độ xem dành cho nhà tuyển dụng. Không thể ứng tuyển.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        if (widget.canApply)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(21),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: AppColors.blue),
                SizedBox(height: 11),
                Text(
                  'Chuẩn bị trước khi ứng tuyển',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Hãy đọc kỹ yêu cầu và chuẩn bị '
                  'CV phù hợp với vị trí. '
                  'Bạn có thể chọn CV có sẵn hoặc tải CV PDF mới.',
                  style: TextStyle(
                    color: AppColors.muted,
                    height: 1.6,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _fact(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.blue, size: 21),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
