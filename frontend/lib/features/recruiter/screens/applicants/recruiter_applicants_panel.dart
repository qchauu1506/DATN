import 'package:flutter/material.dart';

import '../../data/recruiter_applicant_api.dart';
import '../../data/recruiter_job_model.dart';
import 'recruiter_applicant_detail_sheet.dart';
import '../shared/recruiter_candidate_avatar.dart';

class RecruiterApplicantsPanel extends StatefulWidget {
  final String accessToken;
  final List<RecruiterJob> jobs;

  const RecruiterApplicantsPanel({
    super.key,
    required this.accessToken,
    required this.jobs,
  });

  @override
  State<RecruiterApplicantsPanel> createState() =>
      _RecruiterApplicantsPanelState();
}

class _RecruiterApplicantsPanelState extends State<RecruiterApplicantsPanel> {
  static const _blue = Color(0xFF4588DC);
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE1EAF4);
  static const _lightBlue = Color(0xFFEDF5FF);

  late final RecruiterApplicantApi _api;

  List<RecruiterApplication> _applications = [];

  String _selectedJob = '';
  String _selectedStatus = '';

  int _page = 1;
  int _pageSize = 20;
  bool _tableView = false;
  int _total = 0;
  int _totalPages = 1;
  int _requestVersion = 0;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();

    _api = RecruiterApplicantApi(widget.accessToken);

    _load();
  }

  @override
  void didUpdateWidget(covariant RecruiterApplicantsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_selectedJob.isNotEmpty &&
        !widget.jobs.any((job) => job.id == _selectedJob)) {
      _selectedJob = '';
      _page = 1;
      _load();
    }
  }

  Future<void> _load() async {
    final requestId = ++_requestVersion;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.getApplications(
        page: _page,
        limit: _pageSize,
        jobId: _selectedJob.isEmpty ? null : _selectedJob,
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
      );

      if (!mounted || requestId != _requestVersion) {
        return;
      }

      setState(() {
        _applications = response.applications;
        _total = response.total;
        _totalPages = response.totalPages < 1 ? 1 : response.totalPages;
      });
    } catch (error) {
      if (!mounted || requestId != _requestVersion) {
        return;
      }

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted && requestId == _requestVersion) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _changeJob(String? value) {
    setState(() {
      _selectedJob = value ?? '';
      _page = 1;
    });

    _load();
  }

  void _changeStatus(String? value) {
    setState(() {
      _selectedStatus = value ?? '';
      _page = 1;
    });

    _load();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'submitted':
        return _blue;
      case 'reviewing':
        return const Color(0xFFBD8936);
      case 'shortlisted':
      case 'hired':
        return const Color(0xFF278E72);
      case 'interviewing':
        return const Color(0xFF8665C1);
      case 'rejected':
        return const Color(0xFFC16071);
      default:
        return _muted;
    }
  }

  Widget _statusChip(RecruiterApplication app) {
    final color = _statusColor(app.status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        app.statusLabel,
        style: TextStyle(
          fontSize: 12,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _openDetail(RecruiterApplication application) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return RecruiterApplicantDetailSheet(
          application: application,
          api: _api,
        );
      },
    );

    if (changed == true && mounted) {
      await _load();
    }
  }

  // ======================================
  // HEADER
  // ======================================

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF4FF), Color(0xFFF6FAFF)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.groups_2_outlined, color: _blue, size: 29),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quản lý ứng viên',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Xem hồ sơ, CV và theo dõi '
                  'quá trình sơ tuyển.',
                  style: TextStyle(color: _muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================================
  // BỘ LỌC
  // ======================================

  Widget _filters() {
    final statusOptions = <String, String>{
      '': 'Tất cả trạng thái',
      ...RecruiterApplication.statusLabels,
    };

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 620;

          final jobDropdown = DropdownButtonFormField<String>(
            key: ValueKey('job-$_selectedJob'),
            initialValue: _selectedJob,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Tin tuyển dụng',
              prefixIcon: Icon(Icons.work_outline_rounded),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Tất cả công việc'),
              ),
              ...widget.jobs.map(
                (job) => DropdownMenuItem(
                  value: job.id,
                  child: Text(job.title, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: _changeJob,
          );

          final statusDropdown = DropdownButtonFormField<String>(
            key: ValueKey('status-$_selectedStatus'),
            initialValue: _selectedStatus,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Trạng thái',
              prefixIcon: Icon(Icons.filter_alt_outlined),
            ),
            items: statusOptions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _changeStatus,
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(child: jobDropdown),
                const SizedBox(width: 14),
                Expanded(child: statusDropdown),
              ],
            );
          }

          return Column(
            children: [jobDropdown, const SizedBox(height: 14), statusDropdown],
          );
        },
      ),
    );
  }

  // ======================================
  // THẺ HỒ SƠ ỨNG TUYỂN
  // ======================================

  Widget _applicationCard(RecruiterApplication app) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => _openDetail(app),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RecruiterCandidateAvatar(
                    key: ValueKey('avatar-${app.id}'),
                    accessToken: widget.accessToken,
                    applicationId: app.id,
                    radius: 25,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.candidateName.isEmpty
                              ? 'Ứng viên'
                              : app.candidateName,
                          style: const TextStyle(
                            color: _navy,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          app.jobTitle.isEmpty
                              ? 'Tin tuyển dụng'
                              : app.jobTitle,
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _statusChip(app),
                ],
              ),

              const SizedBox(height: 16),

              const Divider(color: _border),

              const SizedBox(height: 9),

              Wrap(
                spacing: 18,
                runSpacing: 10,
                children: [
                  _smallInfo(
                    Icons.mail_outline_rounded,
                    app.email.isEmpty ? 'Chưa có email' : app.email,
                  ),
                  _smallInfo(Icons.schedule_outlined, app.createdText),
                ],
              ),

              const SizedBox(height: 12),

              _smallInfo(
                Icons.picture_as_pdf_outlined,
                app.cvTitle.isNotEmpty
                    ? app.cvTitle
                    : app.cvFileName.isNotEmpty
                    ? app.cvFileName
                    : 'CV đã nộp',
              ),

              const SizedBox(height: 16),

              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _openDetail(app),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Xem hồ sơ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallInfo(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: _blue),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _table(List<RecruiterApplication> apps) {
    return Container(
      decoration: BoxDecoration(color: Colors.white,
        borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            showCheckboxColumn: false,
            columnSpacing: 22, horizontalMargin: 18,
            headingRowColor: WidgetStateProperty.all(_lightBlue),
            dataRowMinHeight: 68, dataRowMaxHeight: 84,
            columns: const [
              DataColumn(label: Text('Ứng viên')),
              DataColumn(label: Text('Email')),
              DataColumn(label: Text('Vị trí ứng tuyển')),
              DataColumn(label: Text('Trạng thái')),
              DataColumn(label: Text('Ngày ứng tuyển')),
              DataColumn(label: Text('Thao tác')),
            ],
            rows: apps.map((app) => DataRow(
              key: ValueKey('application-${app.id}'),
              onSelectChanged: (_) => _openDetail(app),
              cells: [
                DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                  RecruiterCandidateAvatar(
                    key: ValueKey('table-avatar-${app.id}'),
                    accessToken: widget.accessToken,
                    applicationId: app.id,
                    radius: 19,
                  ),
                  const SizedBox(width: 10),
                  SizedBox(width: 150, child: Text(
                    app.candidateName.isEmpty ? 'Ứng viên' : app.candidateName,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _navy, fontWeight: FontWeight.w700))),
                ])),
                DataCell(SizedBox(width: 180,
                    child: Text(app.email, overflow: TextOverflow.ellipsis))),
                DataCell(SizedBox(width: 160, child: Text(app.jobTitle,
                    maxLines: 2, overflow: TextOverflow.ellipsis))),
                DataCell(_statusChip(app)),
                DataCell(Text(app.createdText)),
                DataCell(TextButton.icon(
                  onPressed: () => _openDetail(app),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Xem hồ sơ'))),
              ],
            )).toList(),
          ),
        ),
      ),
    );
  }

  Widget _viewAndPageSize() {
    return Wrap(
      spacing: 10, runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(label: const Text('Thẻ'),
            avatar: const Icon(Icons.view_agenda_outlined, size: 17),
            selected: !_tableView, onSelected: (_) => setState(() => _tableView = false)),
        ChoiceChip(label: const Text('Bảng'),
            avatar: const Icon(Icons.table_rows_outlined, size: 17),
            selected: _tableView, onSelected: (_) => setState(() => _tableView = true)),
        const Text('Hiển thị', style: TextStyle(fontSize: 12, color: _muted)),
        DropdownButton<int>(
          value: _pageSize, isDense: true,
          items: const [5, 10, 20, 50]
              .map((n) => DropdownMenuItem<int>(value: n, child: Text('$n dòng'))).toList(),
          onChanged: _loading ? null : (value) {
            if (value == null || value == _pageSize) return;
            setState(() { _pageSize = value; _page = 1; });
            _load();
          },
        ),
      ],
    );
  }

  // ======================================
  // PHÂN TRANG
  // ======================================

  Widget _pagination() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Trang trước',
          onPressed: _loading || _page <= 1
              ? null
              : () {
                  setState(() => _page--);
                  _load();
                },
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'Trang $_page / $_totalPages',
            style: const TextStyle(color: _navy, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'Trang tiếp',
          onPressed: _loading || _page >= _totalPages
              ? null
              : () {
                  setState(() => _page++);
                  _load();
                },
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  // ======================================
  // NỘI DUNG TRANG
  // ======================================

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),

        const SizedBox(height: 18),

        _filters(),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: Text(
                'Hồ sơ ứng tuyển ($_total)',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Làm mới danh sách',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded, color: _blue),
            ),
          ],
        ),

        const SizedBox(height: 7),
        Align(alignment: Alignment.centerRight, child: _viewAndPageSize()),
        const SizedBox(height: 12),

        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_error != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFBD5868)),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          )
        else if (_applications.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(35),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: const Column(
              children: [
                Icon(Icons.inbox_outlined, color: _blue, size: 48),
                SizedBox(height: 12),
                Text(
                  'Không tìm thấy hồ sơ phù hợp',
                  style: TextStyle(color: _navy, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 6),
                Text(
                  'Thử chọn tin tuyển dụng '
                  'hoặc trạng thái khác.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted),
                ),
              ],
            ),
          )
        else if (_tableView)
          _table(_applications)
        else
          ..._applications.map(_applicationCard),

        if (!_loading && _error == null) ...[
          const SizedBox(height: 10),
          _pagination(),
        ],
      ],
    );
  }
}
