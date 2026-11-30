import 'package:flutter/material.dart';

import '../../data/admin_moderation_api.dart';

/// Màn hình chi tiết riêng cho Admin. Không làm thay đổi danh sách, bộ lọc,
/// phân trang hoặc màn hình quản lý tài khoản hiện tại.
class AdminModerationDetailScreen extends StatefulWidget {
  final String accessToken;
  final bool companies;
  final String id;

  const AdminModerationDetailScreen({
    super.key,
    required this.accessToken,
    required this.companies,
    required this.id,
  });

  @override
  State<AdminModerationDetailScreen> createState() =>
      _AdminModerationDetailScreenState();
}

class _AdminModerationDetailScreenState extends State<AdminModerationDetailScreen> {
  static const _navy = Color(0xFF24365A);
  static const _purple = Color(0xFF7566C6);
  static const _muted = Color(0xFF75839C);
  static const _border = Color(0xFFE4E9F2);
  static const _background = Color(0xFFF5F8FE);

  late final AdminModerationApi _api;
  late Future<ModerationDetail> _future;
  bool _busy = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _api = AdminModerationApi(widget.accessToken);
    _future = _api.detail(companies: widget.companies, id: widget.id);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _actionError = null;
      _future = _api.detail(companies: widget.companies, id: widget.id);
    });
  }

  String _text(dynamic value, {String fallback = 'Chưa cập nhật'}) {
    if (value == null) return fallback;
    final result = '$value'.trim();
    return result.isEmpty ? fallback : result;
  }

  String _date(dynamic value, {bool time = false}) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'Chưa có dữ liệu';
    final d = parsed.toLocal();
    String two(int n) => '$n'.padLeft(2, '0');
    final date = '${two(d.day)}/${two(d.month)}/${d.year}';
    return time ? '$date · ${two(d.hour)}:${two(d.minute)}' : date;
  }

  String _statusLabel(String status) => switch (status) {
    'active' => 'Đang hoạt động',
    'suspended' => 'Đã khóa',
    'published' => 'Đang tuyển',
    'draft' => 'Bản nháp',
    'closed' => 'Đã đóng',
    'removed' => 'Đã gỡ bởi Admin',
    _ => status,
  };

  Color _statusColor(String status) => switch (status) {
    'active' || 'published' => const Color(0xFF20856F),
    'suspended' || 'closed' || 'removed' => const Color(0xFFC05763),
    _ => const Color(0xFF9F7639),
  };

  String _salary(Map<String, dynamic> info) {
    if (info['salaryNegotiable'] == true) return 'Có thể thương lượng';
    final low = info['salaryMin'];
    final high = info['salaryMax'];
    if (low == null && high == null) return 'Chưa công bố';
    String format(dynamic value) {
      final number = num.tryParse('$value');
      if (number == null) return '$value';
      final digits = number.toInt().toString();
      return digits.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
      );
    }
    if (low != null && high != null) {
      return '${format(low)} – ${format(high)}';
    }
    return low != null ? 'Từ ${format(low)}' : 'Đến ${format(high)}';
  }

  Widget _pill(String label, String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: TextStyle(
        color: color, fontWeight: FontWeight.w800, fontSize: 12,
      )),
    );
  }

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [BoxShadow(
          color: _navy.withValues(alpha: 0.035),
          blurRadius: 22,
          offset: const Offset(0, 5),
        )],
      ),
      child: child,
    );
  }

  Widget _heading(IconData icon, String title, {String? subtitle}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(
              color: _navy, fontWeight: FontWeight.w800, fontSize: 17,
            )),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
            ],
          ],
        )),
      ],
    );
  }

  Widget _field(String title, String value, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF0F2F8))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: _purple),
            const SizedBox(width: 9),
          ],
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 5),
              SelectableText(value, style: const TextStyle(
                color: _navy, fontWeight: FontWeight.w600, fontSize: 14,
                height: 1.55,
              )),
            ],
          )),
        ],
      ),
    );
  }

  Widget _miniStat(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        border: Border.all(color: _border),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Icon(icon, color: _purple, size: 23),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _navy, fontWeight: FontWeight.w800,
                fontSize: 14)),
          ],
        )),
      ]),
    );
  }

  Widget _hero(ModerationItem item) {
    final company = widget.companies;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E417E), Color(0xFF7567C6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(children: [
        Positioned(
          right: -30, top: -30,
          child: Icon(company ? Icons.apartment_rounded : Icons.work_rounded,
            color: Colors.white.withValues(alpha: 0.085), size: 190),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(company ? 'HỒ SƠ DOANH NGHIỆP' : 'NỘI DUNG TUYỂN DỤNG',
              style: const TextStyle(color: Color(0xFFDDE2FF), fontSize: 11,
                letterSpacing: 1.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Text(item.title.isEmpty ? 'Chưa cập nhật' : item.title,
              style: const TextStyle(color: Colors.white, fontSize: 25,
                fontWeight: FontWeight.w800, height: 1.3)),
            const SizedBox(height: 10),
            Text(company ? 'Hồ sơ công ty trên Salio' :
                _text(item.data['companyName']),
              style: const TextStyle(color: Color(0xFFE8EAFF), fontSize: 14)),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
              ),
              child: _pill(_statusLabel(item.status), item.status),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _statsRow(List<(IconData, String, String)> stats) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = width >= 750 ? 3 : width >= 500 ? 2 : 1;
      const gap = 12.0;
      final cellWidth = (width - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final entry in stats)
          SizedBox(width: cellWidth, child: _miniStat(entry.$1, entry.$2, entry.$3)),
      ]);
    });
  }

  Widget _textBlock(IconData icon, String heading, dynamic content) {
    return _card(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(icon, heading),
        const SizedBox(height: 16),
        SelectableText(_text(content), style: const TextStyle(
          color: _navy, fontSize: 14, height: 1.8,
        )),
      ],
    ));
  }

  Widget _twoColumns(Widget left, Widget right) {
    return LayoutBuilder(builder: (_, box) {
      if (box.maxWidth < 700) {
        return Column(children: [left, const SizedBox(height: 15), right]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: left),
        const SizedBox(width: 15),
        Expanded(child: right),
      ]);
    });
  }

  Widget _jobDetails(ModerationDetail detail) {
    final info = detail.item.data;
    final removal = info['removal'] is Map
        ? Map<String, dynamic>.from(info['removal'] as Map)
        : <String, dynamic>{};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _statsRow([
        (Icons.payments_outlined, 'Mức lương', _salary(info)),
        (Icons.people_alt_outlined, 'Số lượng tuyển', _text(info['hiringCount'])),
        (Icons.event_outlined, 'Hạn nhận hồ sơ', _date(info['applicationDeadline'])),
      ]),
      const SizedBox(height: 16),
      _twoColumns(
        _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading(Icons.badge_outlined, 'Thông tin vị trí'),
          const SizedBox(height: 12),
          _field('Doanh nghiệp', _text(info['companyName']), icon: Icons.apartment_outlined),
          _field('Khu vực làm việc', _text(info['location']), icon: Icons.place_outlined),
          _field('Hình thức làm việc', _text(info['workplaceType']), icon: Icons.home_work_outlined),
          _field('Loại công việc', _text(info['employmentType']), icon: Icons.work_outline_rounded),
          _field('Lương thương lượng', info['salaryNegotiable'] == true ? 'Có' : 'Không'),
        ])),
        _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading(Icons.calendar_month_outlined, 'Mốc thời gian'),
          const SizedBox(height: 12),
          _field('Ngày tạo tin', _date(info['createdAt'], time: true)),
          _field('Ngày xuất bản', _date(info['publishedAt'], time: true)),
          _field('Hạn ứng tuyển', _date(info['applicationDeadline'], time: true)),
          _field('Cập nhật gần nhất', _date(info['updatedAt'], time: true)),
          _field('Trạng thái doanh nghiệp', _statusLabel(_text(info['companyStatus']))),
        ])),
      ),
      const SizedBox(height: 15),
      _textBlock(Icons.subject_rounded, 'Mô tả công việc', info['description']),
      const SizedBox(height: 15),
      _textBlock(Icons.rule_outlined, 'Yêu cầu ứng viên', info['requirements']),
      const SizedBox(height: 15),
      _textBlock(Icons.card_giftcard_outlined, 'Quyền lợi', info['benefits']),
      if (detail.item.status == 'removed') ...[
        const SizedBox(height: 15),
        _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading(Icons.gpp_bad_outlined, 'Lịch sử gỡ tin'),
          const SizedBox(height: 12),
          _field('Lý do gỡ', _text(removal['reason'])),
          _field('Thời điểm', _date(removal['removedAt'], time: true)),
          _field('Mã Admin thực hiện', _text(removal['adminId'])),
          const Text('Đơn ứng tuyển, lịch phỏng vấn và báo cáo cũ vẫn được bảo toàn.',
            style: TextStyle(color: _muted, height: 1.5)),
        ])),
      ],
      const SizedBox(height: 15),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _heading(Icons.fingerprint_rounded, 'Mã tham chiếu'),
        const SizedBox(height: 12),
        _field('Mã tin tuyển dụng', detail.item.id),
        _field('Mã công ty', _text(info['companyId'])),
        _field('Mã nhà tuyển dụng', _text(info['recruiterId'])),
        _field('Mã danh mục', _text(info['categoryId'])),
      ])),
    ]);
  }

  Widget _companyDetails(ModerationDetail detail) {
    final info = detail.item.data;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _statsRow([
        (Icons.article_outlined, 'Tổng tin tuyển dụng', _text(detail.stats['jobs'])),
        (Icons.campaign_outlined, 'Tin đã xuất bản', _text(detail.stats['publishedJobs'])),
        (Icons.calendar_today_outlined, 'Ngày tạo hồ sơ', _date(info['createdAt'])),
      ]),
      const SizedBox(height: 16),
      _textBlock(Icons.apartment_rounded, 'Giới thiệu doanh nghiệp', info['description']),
      const SizedBox(height: 15),
      _twoColumns(
        _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading(Icons.info_outline_rounded, 'Thông tin doanh nghiệp'),
          const SizedBox(height: 12),
          _field('Tên công ty', _text(info['name'])),
          _field('Ngành nghề', _text(info['industry'])),
          _field('Quy mô', _text(info['companySize'])),
          _field('Mã số thuế', _text(info['taxCode'])),
          _field('Ngày tạo', _date(info['createdAt'], time: true)),
          _field('Cập nhật gần nhất', _date(info['updatedAt'], time: true)),
        ])),
        _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _heading(Icons.contact_mail_outlined, 'Liên hệ và quản lý'),
          const SizedBox(height: 12),
          _field('Email công ty', _text(info['email'])),
          _field('Số điện thoại', _text(info['phone'])),
          _field('Địa chỉ', _text(info['address'])),
          _field('Thành phố / khu vực', _text(info['city'] ?? info['location'])),
          _field('Website', _text(info['website'])),
          _field('Người quản lý', _text(detail.recruiter['fullName'])),
          _field('Email người quản lý', _text(detail.recruiter['email'])),
        ])),
      ),
      const SizedBox(height: 15),
      _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _heading(Icons.fingerprint_rounded, 'Mã tham chiếu'),
        const SizedBox(height: 12),
        _field('Mã công ty', detail.item.id),
        _field('Mã tài khoản quản lý', _text(info['recruiterId'])),
      ])),
    ]);
  }

  Future<void> _change(ModerationItem item) async {
    if (_busy) return;
    final closingJob = !widget.companies;
    final nextStatus = item.status == 'suspended' ? 'active' : 'suspended';
    final title = closingJob
        ? 'Đóng tin tuyển dụng?'
        : nextStatus == 'suspended' ? 'Khóa doanh nghiệp?' : 'Mở khóa doanh nghiệp?';
    final description = closingJob
        ? 'Tin "${item.title}" sẽ ngừng nhận đơn mới. Các hồ sơ và lịch phỏng vấn cũ được giữ lại.'
        : nextStatus == 'suspended'
            ? 'Công ty "${item.title}" sẽ bị ẩn khỏi tìm kiếm công khai và không thể xuất bản tin mới. Dữ liệu cũ được giữ lại.'
            : 'Cho phép công ty "${item.title}" hoạt động trở lại? Tin đã đóng sẽ không tự xuất bản lại.';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(closingJob ? 'Đóng tin' :
              nextStatus == 'suspended' ? 'Khóa công ty' : 'Mở khóa')),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() { _busy = true; _actionError = null; });
    try {
      if (closingJob) {
        await _api.closeJob(item.id);
      } else {
        await _api.setCompanyStatus(item.id, nextStatus);
      }
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(closingJob ? 'Đã đóng tin tuyển dụng.' :
          'Đã cập nhật trạng thái doanh nghiệp.')),
      );
    } catch (error) {
      if (mounted) setState(() => _actionError = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeJob(ModerationItem item) async {
    if (_busy || widget.companies || item.status == 'removed') return;
    String reason = '';
    final confirmedReason = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setLocalState) => AlertDialog(
          title: const Row(children: [
            Icon(Icons.gpp_bad_outlined, color: Color(0xFFC05763)),
            SizedBox(width: 9),
            Expanded(child: Text('Gỡ tin vi phạm')),
          ]),
          content: SizedBox(
            width: 480,
            child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Gỡ tin "${item.title}" khỏi tìm kiếm và dừng nhận hồ sơ mới.',
                  style: const TextStyle(height: 1.5)),
                const SizedBox(height: 12),
                const Text('Dữ liệu ứng tuyển, phỏng vấn và báo cáo sẽ được giữ làm lịch sử xử lý.',
                  style: TextStyle(color: _muted, fontSize: 13, height: 1.5)),
                const SizedBox(height: 16),
                TextField(
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 500,
                  onChanged: (value) => setLocalState(() => reason = value),
                  decoration: const InputDecoration(
                    labelText: 'Lý do gỡ tin *',
                    hintText: 'Ví dụ: Nội dung sai sự thật, vi phạm chính sách...',
                    border: OutlineInputBorder(),
                    helperText: 'Tối thiểu 12 ký tự · lưu vào lịch sử quản trị',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB74658)),
              onPressed: reason.trim().length < 12
                  ? null : () => Navigator.pop(dialogContext, reason.trim()),
              icon: const Icon(Icons.remove_circle_outline),
              label: const Text('Xác nhận gỡ tin'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmedReason == null || confirmedReason.isEmpty) return;
    setState(() { _busy = true; _actionError = null; });
    try {
      await _api.removeJob(item.id, confirmedReason);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Đã gỡ tin vi phạm và lưu lý do kiểm duyệt.'),
      ));
    } catch (error) {
      if (mounted) setState(() => _actionError = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _actions(ModerationItem item) {
  final isCompany = widget.companies;
  final canClose = !isCompany && item.status == 'published';
  final canRemove = !isCompany && item.status != 'removed';

  if (!isCompany && !canClose && !canRemove) {
    return const SizedBox.shrink();
  }

  return _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          Icons.admin_panel_settings_outlined,
          'Thao tác quản trị',
          subtitle: 'Các thay đổi có hiệu lực sau khi bạn xác nhận',
        ),

        const SizedBox(height: 17),

        Row(
          children: [
            if (isCompany || canRemove)
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _busy || (!isCompany && !canClose)
                        ? null
                        : () => _change(item),

                    icon: Icon(
                      isCompany && item.status == 'suspended'
                          ? Icons.lock_open_outlined
                          : Icons.lock_outline,
                      size: 18,
                    ),

                    label: Text(
                      isCompany
                          ? item.status == 'suspended'
                              ? 'Mở khóa công ty'
                              : 'Khóa công ty'
                          : 'Đóng tin tuyển dụng',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),

            if (canRemove)
              const SizedBox(width: 12),

            if (canRemove)
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB74658),
                      side: const BorderSide(
                        color: Color(0xFFE5B5BE),
                      ),
                    ),

                    onPressed: _busy
                        ? null
                        : () => _removeJob(item),

                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      size: 18,
                    ),

                    label: const Text(
                      'Gỡ tin vi phạm',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),

        if (_busy) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(),
        ],

        if (_actionError != null) ...[
          const SizedBox(height: 12),
          Text(
            _actionError!,
            style: const TextStyle(
              color: Color(0xFFB74658),
            ),
          ),
        ],
      ],
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.companies ? 'Chi tiết doanh nghiệp' : 'Chi tiết tin tuyển dụng',
          style: const TextStyle(fontWeight: FontWeight.w800, color: _navy)),
        actions: [IconButton(
          tooltip: 'Tải lại',
          onPressed: _busy ? null : _reload,
          icon: const Icon(Icons.refresh_rounded, color: _purple),
        )],
      ),
      body: FutureBuilder<ModerationDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline_rounded, size: 44,
                  color: Color(0xFFC05763)),
                const SizedBox(height: 12),
                Text('Không tải được dữ liệu: ${snapshot.error}',
                  textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _reload, child: const Text('Thử lại')),
              ]),
            ));
          }
          final detail = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            children: [Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _hero(detail.item),
                const SizedBox(height: 18),
                if (widget.companies)
                  _companyDetails(detail)
                else
                  _jobDetails(detail),
                const SizedBox(height: 18),
                _actions(detail.item),
                const SizedBox(height: 22),
                const Text('SALIO · Khu vực quản trị nội dung',
                  style: TextStyle(color: _muted, fontSize: 12)),
              ]),
            ))],
          );
        },
      ),
    );
  }
}
