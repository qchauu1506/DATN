import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../data/recruiter_applicant_api.dart';
import '../shared/recruiter_candidate_avatar.dart';
import '../../../shared/reports/report_violation_button.dart';

import '../../../shared/ai/career_tools.dart';
import '../../../shared/ai/interview_preparation_screen.dart';

class RecruiterApplicantDetailSheet extends StatefulWidget {
  final RecruiterApplication application;
  final RecruiterApplicantApi api;

  const RecruiterApplicantDetailSheet({
    super.key,
    required this.application,
    required this.api,
  });

  @override
  State<RecruiterApplicantDetailSheet> createState() =>
      _RecruiterApplicantDetailSheetState();
}

class _RecruiterApplicantDetailSheetState
    extends State<RecruiterApplicantDetailSheet> {
  static const _blue = Color(0xFF4588DC);
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE1EAF4);
  static const _surface = Color(0xFFF5F8FD);

  bool _saving = false;
  String? _error;

  String _display(String value) =>
      value.trim().isEmpty ? 'Chưa cung cấp' : value.trim();

  String _formatDate(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return 'Không xác định';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}'
        ' · ${two(date.hour)}:${two(date.minute)}';
  }

  Color _statusColor(String value) {
    switch (value) {
      case 'shortlisted':
      case 'hired':
        return const Color(0xFF218267);
      case 'rejected':
        return const Color(0xFFC15E71);
      case 'interviewing':
        return const Color(0xFF785DC1);
      case 'reviewing':
        return const Color(0xFFAC8038);
      default:
        return _blue;
    }
  }

  Widget _recruitmentSupport(RecruiterApplication app) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hỗ trợ tuyển dụng',
            style: TextStyle(
              color: _navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Tham khảo mức độ phù hợp của hồ sơ '
            'và chuẩn bị nội dung phỏng vấn '
            'cho ứng viên.',
            style: TextStyle(color: _muted, fontSize: 13, height: 1.6),
          ),

          const SizedBox(height: 20),

          _supportAction(
            title: 'Phân tích hồ sơ ứng viên',

            description:
                'Đánh giá kinh nghiệm, kỹ năng '
                'và mức độ đáp ứng yêu cầu công việc.',

            buttonLabel: 'Xem phân tích',

            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MatchingScreen(
                    token: widget.api.accessToken,
                    applicationId: app.id,
                    jobTitle: app.jobTitle,
                  ),
                ),
              );
            },
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Divider(color: _border, height: 1),
          ),

          _supportAction(
            title: 'Chuẩn bị phỏng vấn',

            description:
                'Xây dựng bộ câu hỏi, trọng tâm '
                'đánh giá và gợi ý câu trả lời '
                'dựa trên JD và CV ứng viên.',

            buttonLabel: 'Chuẩn bị câu hỏi',

            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => InterviewPreparationScreen(
                    token: widget.api.accessToken,
                    applicationId: app.id,
                    jobTitle: app.jobTitle,
                    candidateName: app.candidateName,
                    cvName: app.cvTitle.trim().isNotEmpty
                        ? app.cvTitle
                        : app.cvFileName,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _supportAction({
    required String title,
    required String description,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 560;

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _navy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              description,
              style: const TextStyle(color: _muted, fontSize: 13, height: 1.6),
            ),
          ],
        );

        final button = OutlinedButton(
          onPressed: _saving ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: _blue,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            side: const BorderSide(color: _blue),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(buttonLabel),
        );

        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: content),
              const SizedBox(width: 20),
              button,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [content, const SizedBox(height: 12), button],
        );
      },
    );
  }

  Future<void> _openCv() async {
    final app = widget.application;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecruiterCvViewerScreen(
          title: app.cvTitle.isNotEmpty ? app.cvTitle : 'CV ứng viên',
          applicationId: app.id,
          api: widget.api,
        ),
      ),
    );
  }

  // Giữ nguyên luồng cập nhật trạng thái và tải lại bảng sau khi lưu.
  Future<void> _changeStatus(String nextStatus) async {
    if (_saving) return;
    final app = widget.application;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận xử lý hồ sơ'),
        content: Text(
          'Bạn muốn chuyển hồ sơ của ${app.candidateName} sang '
          '"${RecruiterApplication.labelOf(nextStatus)}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.updateStatus(applicationId: app.id, status: nextStatus);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _panel({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FF),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: _blue, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          const Divider(color: _border, height: 1),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    required double width,
  }) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 90),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FD),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEDF1F7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: _blue),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                SelectableText(
                  _display(value),
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(RecruiterApplication app) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF203653), Color(0xFF4D68A4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SALIO  /  HỒ SƠ ỨNG TUYỂN',
            style: TextStyle(
              color: Color(0xFFC9DEFF),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: RecruiterCandidateAvatar(
                  key: ValueKey('detail-avatar-${app.id}'),
                  accessToken: widget.api.accessToken,
                  applicationId: app.id,
                  radius: 36,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.candidateName.isEmpty
                          ? 'Ứng viên'
                          : app.candidateName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _display(app.jobTitle),
                      style: const TextStyle(
                        color: Color(0xFFE2EAFE),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  app.statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _statusColor(app.status),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF506995),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  'Ứng tuyển: ${app.createdText}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contact(RecruiterApplication app) {
    return _panel(
      icon: Icons.contact_page_outlined,
      title: 'Thông tin liên hệ khi ứng tuyển',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final columns = w >= 600 ? 2 : 1;
          final itemWidth = (w - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _infoTile(
                icon: Icons.person_outline,
                label: 'Họ và tên',
                value: app.candidateName,
                width: itemWidth,
              ),
              _infoTile(
                icon: Icons.mail_outline,
                label: 'Email',
                value: app.email,
                width: itemWidth,
              ),
              _infoTile(
                icon: Icons.call_outlined,
                label: 'Số điện thoại',
                value: app.phone,
                width: itemWidth,
              ),
              _infoTile(
                icon: Icons.place_outlined,
                label: 'Địa điểm mong muốn',
                value: app.targetLocation,
                width: itemWidth,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cv(RecruiterApplication app) {
    final fileName = app.cvTitle.isNotEmpty
        ? app.cvTitle
        : (app.cvFileName.isNotEmpty ? app.cvFileName : 'CV đã nộp');
    return _panel(
      icon: Icons.picture_as_pdf_outlined,
      title: 'Hồ sơ CV',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FD),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Color(0xFFCC6676),
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    fileName,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            height: 45,
            child: OutlinedButton.icon(
              onPressed: _openCv,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Xem bản CV đã nộp'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverLetter(RecruiterApplication app) {
    return _panel(
      icon: Icons.description_outlined,
      title: 'Thư giới thiệu',
      child: SelectableText(
        app.coverLetter.trim().isEmpty
            ? 'Ứng viên không gửi thư giới thiệu.'
            : app.coverLetter,
        style: const TextStyle(color: _navy, height: 1.75, fontSize: 14),
      ),
    );
  }

  Widget _history(RecruiterApplication app) {
    final history = app.statusHistory.reversed.toList();
    return _panel(
      icon: Icons.history_rounded,
      title: 'Lịch sử ứng tuyển',
      child: history.isEmpty
          ? const Text(
              'Chưa có lịch sử trạng thái.',
              style: TextStyle(color: _muted),
            )
          : Column(
              children: [
                for (var i = 0; i < history.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == history.length - 1 ? 0 : 17,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _statusColor(
                              history[i]['status']?.toString() ?? '',
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                RecruiterApplication.labelOf(
                                  history[i]['status']?.toString() ?? '',
                                ),
                                style: const TextStyle(
                                  color: _navy,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _formatDate(history[i]['changedAt']),
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Thực hiện bởi: ${history[i]['actorRole'] ?? 'Hệ thống'}',
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _actions(RecruiterApplication app) {
    return _panel(
      icon: Icons.fact_check_outlined,
      title: 'Xử lý hồ sơ',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chọn kết quả sơ tuyển. Mọi thay đổi đều được lưu '
            'vào lịch sử ứng tuyển.',
            style: TextStyle(color: _muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final nextStatus in app.allowedNextStatuses)
                SizedBox(
                  height: 45,
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _changeStatus(nextStatus),
                    child: Text(RecruiterApplication.labelOf(nextStatus)),
                  ),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFB95365))),
          ],
          if (_saving) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.application;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.91,
      child: Container(
        color: _surface,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 10, 13, 12),
              color: Colors.white,
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chi tiết hồ sơ ứng tuyển',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(color: _border, height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 880),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _hero(app),
                        const SizedBox(height: 15),
                        _contact(app),
                        const SizedBox(height: 15),
                        _cv(app),
                        if (app.status != 'withdrawn') ...[
                          const SizedBox(height: 15),
                          _recruitmentSupport(app),
                        ],
                        
                        const SizedBox(height: 15),
                        _coverLetter(app),
                        const SizedBox(height: 15),
                        _history(app),
                        const SizedBox(height: 15),
                        _panel(
                          icon: Icons.flag_outlined,
                          title: 'Phản ánh vi phạm',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nếu hồ sơ có dấu hiệu giả mạo hoặc hành vi không phù hợp, '
                                'bạn có thể gửi báo cáo để Admin xác minh.',
                                style: TextStyle(color: _muted, height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              ReportViolationButton(
                                accessToken: widget.api.accessToken,
                                role: 'recruiter',
                                targetType: 'candidate',
                                targetId: app.candidateId,
                                targetTitle: app.candidateName.isEmpty
                                    ? 'Ứng viên'
                                    : app.candidateName,
                                applicationId: app.id,
                                label: 'Báo cáo ứng viên',
                              ),
                            ],
                          ),
                        ),
                        if (app.allowedNextStatuses.isNotEmpty) ...[
                          const SizedBox(height: 15),
                          _actions(app),
                        ],
                        const SizedBox(height: 25),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================
// MÀN HÌNH XEM CV PDF
// ======================================

class RecruiterCvViewerScreen extends StatefulWidget {
  final String title;
  final String applicationId;
  final RecruiterApplicantApi api;

  const RecruiterCvViewerScreen({
    super.key,
    required this.title,
    required this.applicationId,
    required this.api,
  });

  @override
  State<RecruiterCvViewerScreen> createState() =>
      _RecruiterCvViewerScreenState();
}

class _RecruiterCvViewerScreenState extends State<RecruiterCvViewerScreen> {
  late Future<Uint8List> _pdfFuture;

  @override
  void initState() {
    super.initState();
    _loadPdf();
  }

  void _loadPdf() {
    _pdfFuture = widget.api.getApplicationCv(widget.applicationId);
  }

  void _retry() {
    setState(_loadPdf);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FC),
      appBar: AppBar(
        title: Text(widget.title.isEmpty ? 'CV ứng viên' : widget.title),
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Tải lại PDF',
            onPressed: _retry,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<Uint8List>(
        future: _pdfFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('Đang tải CV PDF...'),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 42,
                      color: Color(0xFFC16071),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Không thể mở CV:\n'
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: _retry,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }

          final bytes = snapshot.data;

          if (bytes == null || bytes.isEmpty) {
            return const Center(child: Text('File CV trống.'));
          }

          return PdfPreview(
            build: (_) async => bytes,
            allowPrinting: false,
            allowSharing: false,
            canChangePageFormat: false,
            canChangeOrientation: false,
          );
        },
      ),
    );
  }
}
