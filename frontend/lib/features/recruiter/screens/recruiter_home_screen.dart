import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/widgets/company_logo.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/config/salio_assets.dart';
import 'discovery/recruiter_discovery_screen.dart';
import '../../../core/widgets/role_bottom_nav.dart';
import '../../../core/widgets/role_top_nav.dart';
import '../../auth/data/auth_api.dart';
import '../data/recruiter_job_api.dart';
import '../data/recruiter_job_model.dart';
import '../../../core/widgets/account_avatar.dart';
import 'jobs/recruiter_job_detail_sheet.dart';
import 'company/recruiter_company_screen.dart';
import 'jobs/recruiter_job_editor_screen.dart';
import 'applicants/recruiter_applicants_panel.dart';
import 'interviews/recruiter_interviews_panel.dart';
import '../../shared/reports/my_reports_screen.dart';

class RecruiterHomeScreen extends StatefulWidget {
  final AuthSession session;
  final VoidCallback onLogout;

  const RecruiterHomeScreen({
    super.key,
    required this.session,
    required this.onLogout,
  });

  @override
  State<RecruiterHomeScreen> createState() => _RecruiterHomeScreenState();
}

class _RecruiterHomeScreenState extends State<RecruiterHomeScreen> {
  late final RecruiterJobApi _api;
  late Future<String> _companyLogoFuture;

  final _searchController = TextEditingController();

  List<RecruiterJob> _jobs = [];

  int _tabIndex = 0;
  static const _tabs = [
          RoleTab(
            label: 'Tổng quan',
            icon: Icons.space_dashboard_outlined,
            selectedIcon: Icons.space_dashboard_rounded,
          ),
          RoleTab(
            label: 'Tin đăng',
            icon: Icons.work_outline_rounded,
            selectedIcon: Icons.work_rounded,
          ),
          RoleTab(
            label: 'Ứng viên',
            icon: Icons.people_outline_rounded,
            selectedIcon: Icons.people_rounded,
          ),
          RoleTab(
            label: 'Phỏng vấn',
            icon: Icons.event_outlined,
            selectedIcon: Icons.event_rounded,
          ),
          RoleTab(label: 'Khám phá', icon: Icons.explore_outlined, selectedIcon: Icons.explore_rounded),
  ];
  String _statusFilter = 'all';
  bool _jobsTableView = false;

  bool _loading = true;
  String? _error;
  String? _busyJobId;

  Future<void> _showJobDetail(RecruiterJob job) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => RecruiterJobDetailSheet(job: job),
    );
  }

  @override
  void initState() {
    super.initState();
    _api = RecruiterJobApi(widget.session.accessToken);
    _companyLogoFuture = _fetchCompanyLogo();
    _loadJobs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadJobs() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Lấy các trang để dashboard đếm tất cả
      // tin tuyển dụng, không chỉ trang đầu.
      final allJobs = <RecruiterJob>[];

      int page = 1;
      int totalPages = 1;

      do {
        final result = await _api.getMyJobs(page: page, limit: 20);

        allJobs.addAll(result.jobs);

        totalPages = result.totalPages > 0 ? result.totalPages : 1;

        page++;
      } while (page <= totalPages);

      if (!mounted) return;

      setState(() {
        _jobs = allJobs;
      });
    } on ApiException catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = 'Không tải được dữ liệu: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  int _count(String status) {
    return _jobs.where((job) => job.status == status).length;
  }

  List<RecruiterJob> get _filteredJobs {
    final keyword = _searchController.text.trim().toLowerCase();

    return _jobs.where((job) {
      final matchesStatus =
          _statusFilter == 'all' || job.status == _statusFilter;

      final matchesSearch =
          keyword.isEmpty ||
          job.title.toLowerCase().contains(keyword) ||
          job.location.toLowerCase().contains(keyword);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'published':
        return AppColors.green;
      case 'draft':
        return AppColors.blue;
      case 'closed':
        return AppColors.muted;
      default:
        return AppColors.navy;
    }
  }

  void _notify(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: error
            ? const Color(0xFFBA5362)
            : const Color(0xFF278E76),
        content: Text(message),
      ),
    );
  }

  Future<void> _confirmAction(RecruiterJob job, String action) async {
    if (_busyJobId != null) return;

    String title;
    String message;

    switch (action) {
      case 'publish':
        title = job.status == 'closed'
            ? 'Đăng lại tin tuyển dụng' : 'Xuất bản tin tuyển dụng';
        message =
            'Tin "${job.title}" sẽ được công khai '
            'cho ứng viên tìm kiếm và ứng tuyển.';
        break;

      case 'close':
        title = 'Đóng tin tuyển dụng';
        message =
            'Tin "${job.title}" sẽ ngừng nhận hồ sơ mới. '
            'Các đơn đã nộp vẫn được giữ lại.';
        break;

      case 'delete':
        title = 'Xóa bản nháp';
        message =
            'Bạn có chắc muốn xóa bản nháp '
            '"${job.title}"? Hành động này '
            'không thể hoàn tác.';
        break;

      default:
        return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Center(
              child: AccountAvatar(
                accessToken: widget.session.accessToken,
                fullName: widget.session.fullName,
                radius: 19,
              ),
            ),
          ),

          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: Text(action == 'delete' ? 'Xóa tin' : 'Xác nhận'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyJobId = job.id);

    try {
      if (action == 'publish') {
        await _api.publishJob(job.id);
      } else if (action == 'close') {
        await _api.closeJob(job.id);
      } else if (action == 'delete') {
        await _api.deleteDraft(job.id);
      }

      if (!mounted) return;

      // Tải lại dữ liệu từ Backend sau khi thay đổi.
      await _loadJobs();

      if (!mounted) return;

      if (_error == null) {
        _notify(
          action == 'publish'
              ? 'Đã xuất bản tin tuyển dụng.'
              : action == 'close'
              ? 'Đã đóng tin tuyển dụng.'
              : 'Đã xóa bản nháp.',
        );
      }
    } on ApiException catch (error) {
      _notify(error.message, error: true);
    } catch (error) {
      _notify(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _busyJobId = null);
      }
    }
  }

  Widget _heading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.muted,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required double width,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 15),
          Text(
            '$count',
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stats() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 750 ? 4 : 2;
        final itemWidth = (width - (columns - 1) * 12) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _statCard(
              width: itemWidth,
              title: 'Tổng tin đăng',
              count: _jobs.length,
              icon: Icons.article_outlined,
              color: AppColors.blue,
            ),
            _statCard(
              width: itemWidth,
              title: 'Đang tuyển',
              count: _count('published'),
              icon: Icons.campaign_outlined,
              color: AppColors.green,
            ),
            _statCard(
              width: itemWidth,
              title: 'Bản nháp',
              count: _count('draft'),
              icon: Icons.edit_note_outlined,
              color: AppColors.blueDark,
            ),
            _statCard(
              width: itemWidth,
              title: 'Đã đóng',
              count: _count('closed'),
              icon: Icons.inventory_2_outlined,
              color: AppColors.muted,
            ),
          ],
        );
      },
    );
  }

  String _jobSalary(RecruiterJob job) {
    if (job.salaryNegotiable) return 'Thỏa thuận';
    final min = job.salaryMin?.toInt();
    final max = job.salaryMax?.toInt();
    if (min == null && max == null) return 'Chưa cập nhật lương';
    if (min != null && max != null) return '$min – $max';
    return min == null ? 'Đến $max' : 'Từ $min';
  }

  // Hai loại nút dùng cùng kích thước để không lệch khi đổi trạng thái.
  Widget _jobActionButtons(RecruiterJob job) {
    final canAct = _busyJobId == null;
    const buttonWidth = 170.0;
    const buttonHeight = 48.0;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: buttonWidth,
          height: buttonHeight,
          child: OutlinedButton.icon(
            onPressed: canAct ? () => _openJobEditor(job) : null,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Chỉnh sửa'),
            style: OutlinedButton.styleFrom(
              shape: shape,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
        if ((job.status == 'draft' || job.status == 'closed') && !job.isExpired)
          SizedBox(
            width: buttonWidth,
            height: buttonHeight,
            child: FilledButton.icon(
              onPressed: canAct ? () => _confirmAction(job, 'publish') : null,
              icon: const Icon(Icons.publish_rounded, size: 18),
              label: Text(job.status == 'closed' ? 'Đăng lại' : 'Xuất bản'),
              style: FilledButton.styleFrom(
                shape: shape,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        if (job.status == 'published')
          SizedBox(
            width: buttonWidth,
            height: buttonHeight,
            child: OutlinedButton.icon(
              onPressed: canAct ? () => _confirmAction(job, 'close') : null,
              icon: const Icon(Icons.lock_outline_rounded, size: 18),
              label: const Text('Đóng tin'),
              style: OutlinedButton.styleFrom(
                shape: shape,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        if (job.status == 'draft')
          SizedBox(
            width: buttonWidth,
            height: buttonHeight,
            child: TextButton.icon(
              onPressed: canAct ? () => _confirmAction(job, 'delete') : null,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Xóa nháp'),
              style: TextButton.styleFrom(
                shape: shape,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        if ((job.status == 'draft' || job.status == 'closed') && job.isExpired)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Cập nhật hạn ứng tuyển trước khi xuất bản.',
              style: TextStyle(color: Color(0xFFC27438), fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _jobCard(RecruiterJob job) {
    final color = _statusColor(job.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(
          color: const Color(0xFF19365B).withValues(alpha: .035),
          blurRadius: 15, offset: const Offset(0, 6),
        )],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 53, height: 53,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Icon(Icons.work_outline_rounded,
                    color: AppColors.blue, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.navy,
                        fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  _meta(Icons.location_on_outlined,
                      job.location.isEmpty ? 'Chưa cập nhật địa điểm' : job.location),
                ],
              )),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(20)),
                child: Text(job.statusLabel,
                    style: TextStyle(color: color, fontSize: 11,
                        fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 17),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFF6F9FF),
                  borderRadius: BorderRadius.circular(13)),
              child: Wrap(spacing: 20, runSpacing: 12, children: [
                _meta(Icons.payments_outlined, _jobSalary(job)),
                _meta(Icons.people_outline_rounded, 'Tuyển ${job.hiringCount}'),
                _meta(Icons.event_outlined, 'Hạn ${job.deadlineText}'),
                if (job.isExpired) _meta(Icons.warning_amber_rounded,
                    'Hết hạn', color: const Color(0xFFC27438)),
              ]),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => _showJobDetail(job),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Xem chi tiết tin'),
            ),
            const Divider(color: AppColors.border),
            const SizedBox(height: 8),
            _jobActionButtons(job),
          ],
        ),
      ),
    );
  }

  Widget _jobTable(List<RecruiterJob> jobs) {
    return Container(
      decoration: BoxDecoration(color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            showCheckboxColumn: false,
            columnSpacing: 23, horizontalMargin: 18,
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF0F6FF)),
            dataRowMinHeight: 68, dataRowMaxHeight: 90,
            columns: const [
              DataColumn(label: Text('Tên tin tuyển dụng')),
              DataColumn(label: Text('Trạng thái')),
              DataColumn(label: Text('Địa điểm')),
              DataColumn(label: Text('Hạn ứng tuyển')),
              DataColumn(label: Text('Số lượng')),
              DataColumn(label: Text('Thao tác')),
            ],
            rows: jobs.map((job) => DataRow(
              key: ValueKey('job-${job.id}'),
              onSelectChanged: (_) => _showJobDetail(job),
              cells: [
                DataCell(SizedBox(width: 230,
                  child: Text(job.title, maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.navy,
                          fontWeight: FontWeight.w700)))),
                DataCell(Text(job.statusLabel,
                    style: TextStyle(color: _statusColor(job.status),
                        fontWeight: FontWeight.w700))),
                DataCell(SizedBox(width: 150,
                    child: Text(job.location, overflow: TextOverflow.ellipsis))),
                DataCell(Text(job.deadlineText)),
                DataCell(Text('${job.hiringCount}')),
                DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                  TextButton(onPressed: () => _showJobDetail(job),
                      child: const Text('Xem')),
                  TextButton(onPressed: _busyJobId != null ? null
                      : () => _openJobEditor(job), child: const Text('Sửa')),
                  if (job.status == 'draft' || job.status == 'closed')
                    TextButton(onPressed: _busyJobId != null || job.isExpired
                      ? null : () => _confirmAction(job, 'publish'),
                      child: Text(job.status == 'closed' ? 'Đăng lại' : 'Xuất bản')),
                  if (job.status == 'published')
                    TextButton(onPressed: _busyJobId != null ? null
                      : () => _confirmAction(job, 'close'), child: const Text('Đóng')),
                  if (job.status == 'draft')
                    IconButton(tooltip: 'Xóa nháp',
                        onPressed: _busyJobId != null ? null
                            : () => _confirmAction(job, 'delete'),
                        icon: const Icon(Icons.delete_outline, size: 19)),
                ])),
              ],
            )).toList(),
          ),
        ),
      ),
    );
  }

  Widget _viewSelector({required bool table, required ValueChanged<bool> onChanged}) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ChoiceChip(label: const Text('Thẻ'),
        avatar: const Icon(Icons.view_agenda_outlined, size: 17),
        selected: !table, onSelected: (_) => onChanged(false)),
      const SizedBox(width: 8),
      ChoiceChip(label: const Text('Bảng'),
        avatar: const Icon(Icons.table_rows_outlined, size: 17),
        selected: table, onSelected: (_) => onChanged(true)),
    ]);
  }

  Widget _meta(IconData icon, String label, {Color color = AppColors.muted}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: color, fontSize: 12)),
      ],
    );
  }

  Widget _errorBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, size: 39, color: Color(0xFFBA5362)),
          const SizedBox(height: 10),
          Text(_error ?? 'Đã xảy ra lỗi.', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadJobs,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  Widget _emptyBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.folder_open_outlined,
            color: AppColors.blue,
            size: 45,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _overviewBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;
        return Stack(children: [
          Positioned.fill(child: Image.asset(SalioAssets.recruiter, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF285FC0)))),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [const Color(0xFF173758).withValues(alpha: .86), const Color(0xFF285FC0).withValues(alpha: .36)])))),
          Padding(padding: EdgeInsets.all(wide ? 28 : 19), child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('SALIO · TUYỂN DỤNG', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
              const SizedBox(height: 10),
              Text('Kết nối đúng người,\nxây dựng đội ngũ mạnh.', style: TextStyle(color: Colors.white, fontSize: wide ? 29 : 23, fontWeight: FontWeight.w800, height: 1.25)),
              const SizedBox(height: 10),
              const Text('Quản lý tin tuyển dụng và tìm kiếm ứng viên phù hợp.', style: TextStyle(color: Colors.white, fontSize: 13)),
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 8, children: [
                SizedBox(width: 190, height: 48, child: FilledButton.icon(onPressed: () => _openJobEditor(), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Đăng tin'), style: FilledButton.styleFrom(minimumSize: Size.zero, padding: const EdgeInsets.symmetric(horizontal: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), backgroundColor: Colors.white, foregroundColor: AppColors.blueDark))),
                SizedBox(width: 190, height: 48, child: OutlinedButton.icon(onPressed: _openCompany, icon: const Icon(Icons.apartment_rounded, size: 18), label: const Text('Hồ sơ công ty'), style: OutlinedButton.styleFrom(minimumSize: Size.zero, padding: const EdgeInsets.symmetric(horizontal: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)))),
              ]),
            ])),
            if (wide) const SizedBox(width: 160),
          ])),
        ]);
      }),
    );
  }

  Widget _overviewPage() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(50),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null) return _errorBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          'Tổng quan tuyển dụng',
          'Theo dõi các tin đăng và hoạt động '
              'tuyển dụng của bạn trên Salio.',
        ),

        const SizedBox(height: 16),
        _overviewBanner(),
        const SizedBox(height: 23),

        _stats(),

        const SizedBox(height: 30),

        Row(
          children: [
            const Expanded(
              child: Text(
                'Tin đăng gần đây',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() => _tabIndex = 1);
              },
              child: const Text('Xem tất cả'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (_jobs.isEmpty)
          _emptyBox(
            'Chưa có tin tuyển dụng. '
            'Bạn sẽ có thể tạo bản nháp trong '
            'bước quản lý tin tiếp theo.',
          )
        else
          for (final job in _jobs.take(5)) _jobCard(job),
      ],
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _statusFilter == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _statusFilter = value);
      },
    );
  }

  Widget _jobsPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          'Quản lý tin tuyển dụng',
          'Xem, tìm kiếm và thay đổi trạng thái '
              'các tin của công ty.',
        ),

        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _openJobEditor(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Đăng tin tuyển dụng'),
          ),
        ),

        const SizedBox(height: 20),

        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Tìm theo tên tin hoặc địa điểm...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),

        const SizedBox(height: 14),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _filterChip('all', 'Tất cả'),
            _filterChip('published', 'Đang tuyển'),
            _filterChip('draft', 'Bản nháp'),
            _filterChip('closed', 'Đã đóng'),
          ],
        ),

        const SizedBox(height: 12),
        Align(alignment: Alignment.centerRight,
          child: _viewSelector(table: _jobsTableView,
              onChanged: (v) => setState(() => _jobsTableView = v))),

        const SizedBox(height: 20),

        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(45),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_error != null)
          _errorBox()
        else if (_filteredJobs.isEmpty)
          _emptyBox(
            _jobs.isEmpty
                ? 'Bạn chưa có tin tuyển dụng nào.'
                : 'Không tìm thấy tin phù hợp với '
                      'bộ lọc hiện tại.',
          )
        else if (_jobsTableView)
          _jobTable(_filteredJobs)
        else
          for (final job in _filteredJobs) _jobCard(job),
      ],
    );
  }

  
  // Đọc logo doanh nghiệp, không dùng avatar tài khoản cá nhân.
  Future<String> _fetchCompanyLogo() async {
    try {
      final response = await http.get(
        ApiConfig.uri('/api/company-media/me'),
        headers: {
          'Authorization': 'Bearer ${widget.session.accessToken}',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return '';
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is! Map || json['success'] == false || json['data'] is! Map) {
        return '';
      }
      final data = json['data'] as Map;
      final id = data['companyId']?.toString() ?? '';
      if (data['hasLogo'] == true && id.isNotEmpty) {
        return ApiConfig.uri('/api/company-media/${Uri.encodeComponent(id)}/logo')
            .replace(queryParameters: {'v': '${DateTime.now().millisecondsSinceEpoch}'})
            .toString();
      }
      return data['logoUrl']?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  void _refreshCompanyLogo() {
    if (!mounted) return;
    setState(() => _companyLogoFuture = _fetchCompanyLogo());
  }

  Widget _companyAvatar() {
    return FutureBuilder<String>(
      future: _companyLogoFuture,
      builder: (context, snapshot) => CompanyLogo(
        url: snapshot.data ?? '', size: 40, radius: 20,
      ),
    );
  }

  Future<void> _openCompany() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RecruiterCompanyScreen(accessToken: widget.session.accessToken),
      ),
    );
    // Sau khi đổi logo trong hồ sơ, cập nhật ngay navbar.
    _refreshCompanyLogo();
  }

  Future<void> _openJobEditor([RecruiterJob? job]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RecruiterJobEditorScreen(
          accessToken: widget.session.accessToken,
          job: job,
        ),
      ),
    );

    if (!mounted) return;

    if (saved == true) {
      await _loadJobs();

      if (!mounted) return;

      if (_error == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              job == null
                  ? 'Đã lưu tin tuyển dụng. Danh sách đã cập nhật.'
                  : 'Đã cập nhật tin tuyển dụng.',
            ),
          ),
        );
      }
    }
  }

  Widget _currentPage() {
    switch (_tabIndex) {
      case 0:
        return _overviewPage();

      case 1:
        return _jobsPage();

      case 2:
        return RecruiterApplicantsPanel(
          accessToken: widget.session.accessToken,
          jobs: _jobs,
        );

      
case 3:
  return RecruiterInterviewsPanel(
    accessToken: widget.session.accessToken,
  );

      default:
        return _overviewPage();
    }
  }

  List<Widget> _headerActions({required bool desktop}) => [
          IconButton(
            tooltip: 'Báo cáo của tôi',
            icon: const Icon(Icons.flag_outlined, color: AppColors.blue),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MyReportsScreen(
                  accessToken: widget.session.accessToken,
                  role: 'recruiter',
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Hồ sơ công ty',
            onPressed: _openCompany,
            icon: const Icon(Icons.apartment_rounded, color: AppColors.blue),
          ),

          IconButton(
            tooltip: 'Làm mới dữ liệu',
            onPressed: _loading ? null : () {
              _refreshCompanyLogo();
              _loadJobs();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (!desktop) PopupMenuButton<String>(
            tooltip: 'Tài khoản nhà tuyển dụng',
            onSelected: (value) { if (value == 'logout') widget.onLogout(); },
            itemBuilder: (_) => const [PopupMenuItem<String>(value: 'logout', child: Text('Đăng xuất'))],
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _companyAvatar()),
          ),
          const SizedBox(width: 7),
  ];

  @override
  Widget build(BuildContext context) {
    final wideNav = RoleTopNav.useTopNav(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: wideNav ? RoleTopNav(
        index: _tabIndex,
        color: AppColors.blue,
        tabs: _tabs,
        onSelected: (index) => setState(() => _tabIndex = index),
        roleLabel: 'Nhà tuyển dụng',
        accountName: widget.session.fullName,
        onLogout: widget.onLogout,
        avatar: _companyAvatar(),
        actions: _headerActions(desktop: true),
      ) : AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(11),
              ),
              clipBehavior: Clip.antiAlias,
                child: Image.asset(SalioAssets.logo, width: 36, height: 36, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.business_center_outlined, color: AppColors.blue, size: 21)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Salio',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    widget.session.fullName.isEmpty
                        ? 'Nhà tuyển dụng'
                        : widget.session.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: _headerActions(desktop: false),
      ),

      body: _tabIndex == 4 ? RecruiterDiscoveryScreen(session: widget.session) : RefreshIndicator(
        onRefresh: _loadJobs,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 23, 18, 30),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: _currentPage(),
            ),
          ),
        ),
      ),

      bottomNavigationBar: wideNav ? null : RoleBottomNav(
        index: _tabIndex,
        color: AppColors.blue,
        onSelected: (index) {
          setState(() => _tabIndex = index);
        },
        tabs: _tabs,
      ),
    );
  }
}
