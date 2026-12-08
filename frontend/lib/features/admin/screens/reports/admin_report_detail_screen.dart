import 'package:flutter/material.dart';

import '../../data/admin_reports_api.dart';
import '../../data/admin_moderation_api.dart';
import '../moderation/admin_moderation_detail_screen.dart';
import '../users/admin_user_detail_screen.dart';

class AdminReportDetailScreen extends StatefulWidget {
  final String accessToken;
  final String reportId;

  const AdminReportDetailScreen({
    super.key,
    required this.accessToken,
    required this.reportId,
  });

  @override
  State<AdminReportDetailScreen> createState() => _AdminReportDetailScreenState();
}

class _AdminReportDetailScreenState extends State<AdminReportDetailScreen> {
  static const _navy = Color(0xFF24365A);
  static const _purple = Color(0xFF7566C6);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);
  static const _background = Color(0xFFF5F8FE);

  late final AdminReportsApi _reportsApi;
  late final AdminModerationApi _moderationApi;
  late Future<AdminViolationReportDetail> _future;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _reportsApi = AdminReportsApi(widget.accessToken);
    _moderationApi = AdminModerationApi(widget.accessToken);
    _future = _reportsApi.getReport(widget.reportId);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _reportsApi.getReport(widget.reportId);
      _error = null;
    });
  }

  String _display(Object? value, {String fallback = 'Chưa cung cấp'}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  String _date(DateTime? value) {
    if (value == null) return 'Chưa có dữ liệu';
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }

  Widget _heading(IconData icon, String title) {
    return Row(children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFFF0EEFC),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: _purple, size: 21),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(title, style: const TextStyle(
        color: _navy, fontWeight: FontWeight.w800, fontSize: 17,
      ))),
    ]);
  }

  Widget _field(String name, String value, {bool selectable = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 5),
          selectable
              ? SelectableText(value, style: const TextStyle(
                  color: _navy, fontWeight: FontWeight.w600, height: 1.6,
                ))
              : Text(value, style: const TextStyle(
                  color: _navy, fontWeight: FontWeight.w600, height: 1.6,
                )),
        ],
      ),
    );
  }

  Color _statusColor(String status) => switch (status) {
        'pending' => const Color(0xFFE9A340),
        'reviewing' => const Color(0xFF558ED4),
        'resolved' => const Color(0xFF32876D),
        'dismissed' => const Color(0xFF9297A5),
        _ => Colors.white,
      };

  Widget _hero(AdminViolationReport report) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF303F80), Color(0xFF7664BE)],
        ),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SALIO · HỒ SƠ BÁO CÁO', style: TextStyle(
          color: Color(0xFFDDD8FF), fontSize: 11,
          fontWeight: FontWeight.w800, letterSpacing: 1.2,
        )),
        const SizedBox(height: 10),
        Text(report.reasonLabel, style: const TextStyle(
          color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800,
        )),
        const SizedBox(height: 8),
        Text('Đối tượng: ${report.typeLabel}', style: const TextStyle(
          color: Color(0xFFECE9FF), height: 1.5,
        )),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _statusColor(report.status).withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(report.statusLabel, style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w800,
          )),
        ),
      ]),
    );
  }

  Future<void> _openTarget(AdminViolationReport report) async {
    if (report.targetId.isEmpty) return;
    if (report.targetType == 'candidate') {
      await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
        builder: (_) => AdminUserDetailScreen(
          accessToken: widget.accessToken,
          userId: report.targetId,
        ),
      ));
    } else if (report.targetType == 'job' || report.targetType == 'company') {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => AdminModerationDetailScreen(
          accessToken: widget.accessToken,
          companies: report.targetType == 'company',
          id: report.targetId,
        ),
      ));
    } else {
      return;
    }
    if (mounted) _reload();
  }

  Future<void> _updateReport(AdminViolationReport report) async {
    if (_busy) return;
    final selectedStart = report.status == 'pending' ? 'reviewing' : 'resolved';
    String status = selectedStart;
    String note = report.adminNote;
    String? validation;

    final submitted = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Cập nhật xử lý báo cáo'),
          content: SizedBox(
            width: 430,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: status,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Trạng thái mới'),
                items: [
                  if (report.status == 'pending') const DropdownMenuItem(value: 'reviewing', child: Text('Đang xem xét')),
                  const DropdownMenuItem(value: 'resolved', child: Text('Đã giải quyết')),
                  const DropdownMenuItem(value: 'dismissed', child: Text('Đã bác bỏ')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => status = value);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                initialValue: note,
                maxLines: 4,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: 'Ghi chú của Admin',
                  hintText: 'Căn cứ xác minh và kết quả xử lý...',
                  errorText: validation,
                  alignLabelWithHint: true,
                ),
                onChanged: (value) => note = value,
              ),
              const Text(
                'Chỉ đánh dấu đã giải quyết sau khi đã kiểm tra và xử lý thực tế.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (status != 'reviewing' && note.trim().length < 10) {
                  setDialogState(() => validation = 'Ghi chú kết thúc tối thiểu 10 ký tự.');
                  return;
                }
                Navigator.pop(dialogContext, {
                  'status': status,
                  'adminNote': note.trim(),
                });
              },
              child: const Text('Lưu kết quả'),
            ),
          ],
        ),
      ),
    );
    if (submitted == null || !mounted) return;
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      await _reportsApi.updateStatus(
        reportId: report.id,
        status: submitted['status']!,
        adminNote: submitted['adminNote']!,
      );
      if (!mounted) return;
      _changed = true;
      _reload();
      setState(() => _notice = 'Đã cập nhật kết quả xử lý báo cáo.');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeJob(AdminViolationReport report) async {
    if (_busy || report.targetId.isEmpty || report.targetType != 'job') return;
    String reason = '';
    String? validation;
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Gỡ tin tuyển dụng vi phạm?'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                'Tin sẽ không còn hiển thị công khai. Đơn ứng tuyển và lịch sử '
                'liên quan vẫn được giữ để truy vết.',
              ),
              const SizedBox(height: 14),
              TextFormField(
                maxLines: 4,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'Lý do gỡ tin',
                  alignLabelWithHint: true,
                  errorText: validation,
                ),
                onChanged: (value) => reason = value,
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (reason.trim().length < 12) {
                  setDialogState(() => validation = 'Nhập ít nhất 12 ký tự.');
                  return;
                }
                Navigator.pop(dialogContext, reason.trim());
              },
              icon: const Icon(Icons.remove_circle_outline_rounded),
              label: const Text('Xác nhận gỡ tin'),
            ),
          ],
        ),
      ),
    );
    if (confirmedReason == null || !mounted) return;
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      await _moderationApi.removeJob(report.targetId, confirmedReason);
      if (!mounted) return;
      _changed = true;
      _reload();
      setState(() => _notice =
        'Đã gỡ tin. Báo cáo chưa được tự động đánh dấu hoàn tất; '
        'hãy cập nhật trạng thái và ghi chú sau khi xác minh.');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moderateReview(AdminViolationReportDetail info) async {
    if (_busy) return;
    final status = info.target['status']?.toString();
    final version = info.target['updatedAt']?.toString() ?? '';
    if (!const ['visible', 'hidden'].contains(status) || version.isEmpty) return;
    final hide = status == 'visible';
    String reason = '';
    String? validation;
    final confirmed = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(hide ? 'Ẩn đánh giá vi phạm?' : 'Khôi phục đánh giá?'),
          content: SizedBox(width: 440, child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(hide
                ? 'Đánh giá sẽ không còn hiển thị hoặc được tính vào điểm trung bình. Chỉ ẩn khi có căn cứ vi phạm, không phải vì số sao thấp.'
                : 'Đánh giá sẽ được hiển thị và tính lại vào điểm trung bình.'),
              const SizedBox(height: 14),
              TextFormField(maxLines: 4, maxLength: 1000,
                decoration: InputDecoration(labelText: 'Lý do kiểm duyệt', errorText: validation),
                onChanged: (v) => reason = v),
            ],
          ))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
            FilledButton(onPressed: () {
              if (reason.trim().length < 10) {
                setDialogState(() => validation = 'Nhập ít nhất 10 ký tự.');
                return;
              }
              Navigator.pop(dialogContext, reason.trim());
            }, child: Text(hide ? 'Xác nhận ẩn' : 'Khôi phục')),
          ],
        ),
      ),
    );
    if (confirmed == null || !mounted) return;
    setState(() { _busy = true; _error = null; _notice = null; });
    try {
      await _reportsApi.moderateReview(reviewId: info.report.targetId,
        status: hide ? 'hidden' : 'visible', reason: confirmed,
        expectedUpdatedAt: version);
      if (!mounted) return;
      _changed = true;
      _reload();
      setState(() => _notice = hide
        ? 'Đã ẩn đánh giá. Hãy cập nhật trạng thái báo cáo nếu chưa kết thúc.'
        : 'Đã khôi phục đánh giá. Trạng thái báo cáo không thay đổi.');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _actions(AdminViolationReportDetail info) {
    final report = info.report;
    final isReview = report.targetType == 'company_review';
    final reviewStatus = info.target['status']?.toString();
    return _panel(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(Icons.admin_panel_settings_outlined, 'Thao tác quản trị'),
        const SizedBox(height: 17),
        LayoutBuilder(builder: (context, constraints) {
          final actions = <Widget>[
            if (!isReview) OutlinedButton.icon(
              onPressed: _busy || report.targetId.isEmpty ? null
                  : () => _openTarget(report),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Xem đối tượng'),
            ),
            if (report.targetType == 'job')
              OutlinedButton.icon(
                onPressed: _busy || report.targetId.isEmpty ? null
                    : () => _removeJob(report),
                icon: const Icon(Icons.remove_circle_outline_rounded),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFC35464),
                  side: const BorderSide(color: Color(0xFFE6ADB4)),
                ),
                label: const Text('Gỡ tin vi phạm'),
              ),
            if (isReview && const ['visible', 'hidden'].contains(reviewStatus))
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _moderateReview(info),
                icon: Icon(reviewStatus == 'visible' ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                label: Text(reviewStatus == 'visible' ? 'Ẩn đánh giá' : 'Khôi phục đánh giá'),
                style: OutlinedButton.styleFrom(foregroundColor: reviewStatus == 'visible' ? const Color(0xFFC35464) : const Color(0xFF25856D)),
              ),
            FilledButton.icon(
              onPressed: _busy || const ['resolved', 'dismissed'].contains(report.status) ? null : () => _updateReport(report),
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('Cập nhật xử lý'),
            ),
          ];
          final width = constraints.maxWidth >= 760
              ? (constraints.maxWidth - 24) / 3
              : constraints.maxWidth >= 480
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: actions.map((action) => SizedBox(
              width: width,
              height: 48,
              child: action,
            )).toList(),
          );
        }),
        if (_busy) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!, style: const TextStyle(color: Color(0xFFBC5365))),
        ],
        if (_notice != null) ...[
          const SizedBox(height: 14),
          Text(_notice!, style: const TextStyle(
            color: Color(0xFF25856D), height: 1.5,
          )),
        ],
      ],
    ));
  }

  Widget _content(AdminViolationReportDetail info) {
    final report = info.report;
    final reporterName = info.reporter['fullName'] ?? info.reporter['name']
        ?? report.reporterName;
    final reporterEmail = info.reporter['email'] ?? report.reporterEmail;
    final targetName = info.target['title'] ?? info.target['name']
        ?? report.targetName;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hero(report),
          const SizedBox(height: 17),
          LayoutBuilder(builder: (context, constraints) {
            final widgets = <Widget>[
              _panel(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading(Icons.report_outlined, 'Nội dung phản ánh'),
                  _field('Lý do', report.reasonLabel),
                  _field('Mô tả của người báo cáo',
                    _display(report.description), selectable: true),
                  _field('Ngày gửi', _date(report.createdAt)),
                  _field('Mã báo cáo', report.id, selectable: true),
                ],
              )),
              _panel(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _heading(Icons.person_outline_rounded, 'Người gửi báo cáo'),
                  _field('Họ tên', _display(reporterName)),
                  _field('Email', _display(reporterEmail)),
                  _field('Mã tài khoản', _display(report.reporterId),
                    selectable: true),
                  const Divider(height: 35),
                  _heading(Icons.apartment_rounded, 'Đối tượng bị báo cáo'),
                  _field('Loại', report.typeLabel),
                  _field('Tên', _display(targetName)),
                  _field('Mã đối tượng', _display(report.targetId),
                    selectable: true),
                  if (info.target['status'] != null)
                    _field('Trạng thái đối tượng', report.targetType == 'company_review'
                      ? (switch (info.target['status']) { 'visible' => 'Đang hiển thị', 'hidden' => 'Đã ẩn', _ => 'Không còn tồn tại' })
                      : _display(info.target['status'])),
                  if (report.targetType == 'company_review') ...[
                    _field('Số sao hiện tại', _display(info.target['rating'])),
                    _field('Nhận xét hiện tại', _display(info.target['comment'], fallback: 'Không có nhận xét'), selectable: true),
                    _field('Cập nhật đánh giá', _date(DateTime.tryParse('${info.target['updatedAt']}'))),
                    if (info.target['reportedRating'] != null) ...[
                      const Divider(height: 30),
                      _field('Số sao lúc báo cáo', _display(info.target['reportedRating'])),
                      _field('Nhận xét lúc báo cáo', _display(info.target['reportedComment'], fallback: 'Không có nhận xét'), selectable: true),
                      _field('Phiên bản lúc báo cáo', _date(DateTime.tryParse('${info.target['reportedUpdatedAt']}'))),
                    ],
                    if (info.target['moderationReason']?.toString().isNotEmpty == true)
                      _field('Lý do kiểm duyệt gần nhất', _display(info.target['moderationReason'])),
                  ],
                ],
              )),
            ];
            if (constraints.maxWidth < 760) {
              return Column(children: [
                widgets[0], const SizedBox(height: 15), widgets[1],
              ]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: widgets[0]),
              const SizedBox(width: 15),
              Expanded(child: widgets[1]),
            ]);
          }),
          const SizedBox(height: 16),
          _panel(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(Icons.fact_check_outlined, 'Kết quả xử lý'),
              _field('Trạng thái hiện tại', report.statusLabel),
              _field('Ghi chú của Admin', _display(report.adminNote)),
              _field('Thời điểm xử lý', _date(report.handledAt)),
              if (report.handledBy.isNotEmpty)
                _field('Mã Admin xử lý', report.handledBy, selectable: true),
            ],
          )),
          const SizedBox(height: 16),
          _actions(info),
          const SizedBox(height: 30),
        ]),
      ))],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Chi tiết báo cáo'),
        backgroundColor: Colors.white,
        leading: BackButton(onPressed: () => Navigator.pop(context, _changed)),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh_rounded, color: _purple),
          ),
        ],
      ),
      body: FutureBuilder<AdminViolationReportDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(25),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Không tải được báo cáo: ${snapshot.error}',
                  textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _reload,
                  child: const Text('Thử lại')),
              ]),
            ));
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('Không có thông tin báo cáo.'));
          }
          return _content(snapshot.data!);
        },
      ),
    );
  }
}
