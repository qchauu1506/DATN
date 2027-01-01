
import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/widgets/company_logo.dart';
import '../../../../core/widgets/salio_banner.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/candidate_api.dart';
import '../../widgets/candidate_page_banner.dart';

class CandidateApplicationsScreen extends StatefulWidget {
  final String accessToken;
  final ValueChanged<String> onReapply;

  const CandidateApplicationsScreen({
    super.key,
    required this.accessToken,
    required this.onReapply,
  });

  @override
  State<CandidateApplicationsScreen> createState() =>
      _CandidateApplicationsScreenState();
}

class _CandidateApplicationsScreenState
    extends State<CandidateApplicationsScreen> {
  late final CandidateApi _api;

  final List<Map<String, dynamic>> _applications = [];

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _filter = 'all';

  int _page = 0;
  int _totalPages = 1;
  int _total = 0;

  static const _statuses = <String, String>{
    'all': 'Tất cả',
    'submitted': 'Đã nộp',
    'reviewing': 'Đang xét',
    'shortlisted': 'Qua sơ tuyển',
    'interviewing': 'Phỏng vấn',
    'hired': 'Trúng tuyển',
    'rejected': 'Từ chối',
    'withdrawn': 'Đã rút',
  };

  static const _metaStyle = TextStyle(
    color: AppColors.muted,
    fontSize: 12,
  );

  @override
  void initState() {
    super.initState();
    _api = CandidateApi(widget.accessToken);
    _load();
  }

  String _read(dynamic value) => value?.toString() ?? '';

  int _number(dynamic value, int fallback) =>
      int.tryParse(_read(value)) ?? fallback;

  String _date(dynamic value) {
    final d = DateTime.tryParse(_read(value))?.toLocal();
    if (d == null) return 'Chưa cập nhật';

    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'hired':
        return const Color(0xFF18866D);
      case 'rejected':
      case 'withdrawn':
        return const Color(0xFFB65B65);
      case 'shortlisted':
      case 'interviewing':
        return const Color(0xFF7762B9);
      case 'reviewing':
        return const Color(0xFFB27B27);
      default:
        return AppColors.blue;
    }
  }

  // ==================== TẢI DỮ LIỆU ====================

  Future<void> _load({bool more = false}) async {
    if (more && (_loading || _loadingMore || _page >= _totalPages)) {
      return;
    }

    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });

    try {
      final nextPage = more ? _page + 1 : 1;

      final json = await _api.get(
        '/api/applications/me',
        query: {
          'page': '$nextPage',
          'limit': '10',
        },
      );

      final data = json['data'];

      if (data is! Map || data['applications'] is! List) {
        throw const FormatException('Thiếu danh sách ứng tuyển.');
      }

      final rawList = data['applications'] as List;

      final pagination = data['pagination'] is Map
          ? data['pagination'] as Map
          : <String, dynamic>{};

      final items = rawList
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (!mounted) return;

      setState(() {
        if (more) {
          _applications.addAll(items);
        } else {
          _applications
            ..clear()
            ..addAll(items);
        }

        _page = _number(pagination['page'], nextPage);
        _totalPages = _number(pagination['totalPages'], 1);
        _total = _number(
          pagination['total'],
          _applications.length,
        );

        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  // ==================== RÚT ĐƠN ====================

  Future<void> _withdraw(Map<String, dynamic> app) async {
    final id = _read(app['id'] ?? app['_id']);

    if (id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rút đơn ứng tuyển?'),
        content: Text(
          'Bạn có chắc muốn rút đơn cho vị trí '
          '"${_read(app['jobTitle'])}"?\n\n'
          'Đơn đã rút không thể tiếp tục quy trình tuyển dụng.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận rút'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _api.patch(
        '/api/applications/me/$id/withdraw',
        {},
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rút đơn ứng tuyển thành công.'),
        ),
      );

      await _load();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  // ==================== ẢNH CÔNG VIỆC ====================

  Widget _applicationImage(Map<String, dynamic> app) {
    final rawId = app['jobId'];

    final jobId = _read(
      rawId is Map ? rawId['_id'] ?? rawId['id'] : rawId,
    ).trim();

    final id = Uri.encodeComponent(jobId);

    final logo = CompanyLogo(
      url: jobId.isEmpty
          ? ''
          : ApiConfig.uri(
              '/api/company-media/public/job-logo/$id',
            ).toString(),
      size: 64,
      radius: 10,
    );

    if (jobId.isEmpty) return logo;

    return SizedBox.square(
      dimension: 64,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          ApiConfig.uri('/api/jobs/$id/cover').toString(),
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => logo,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : logo,
        ),
      ),
    );
  }

  // ==================== STYLE BUTTON ====================

  ButtonStyle _filledActionStyle() {
    return FilledButton.styleFrom(
      backgroundColor: AppColors.blueDark,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  ButtonStyle _outlineActionStyle(Color color) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      backgroundColor: Colors.white,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      side: BorderSide(
        color: color.withValues(alpha: .35),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ==================== TRẠNG THÁI ====================

  Widget _statusLabel(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            _statuses[status] ?? status,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== CHI TIẾT HỒ SƠ ====================

  void _showDetails(Map<String, dynamic> app) {
    final history = app['statusHistory'] is List
        ? app['statusHistory'] as List
        : <dynamic>[];

    final rawContact = app['contactSnapshot'];

    final contact = rawContact is Map
        ? Map<String, dynamic>.from(rawContact)
        : <String, dynamic>{};

    final status = _read(app['status']);
    final coverLetter = _read(app['coverLetter']);

    showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 24,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 780,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  24, 12, 12, 12,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Chi tiết đơn ứng tuyển',
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () =>
                          Navigator.of(dialogContext).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(
                height: 1,
                color: AppColors.border,
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 540;

                          return Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  _applicationImage(app),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _read(app['jobTitle']),
                                          style: const TextStyle(
                                            color: AppColors.navy,
                                            fontSize: 21,
                                            fontWeight: FontWeight.w700,
                                            height: 1.3,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          _read(app['companyName']),
                                          style: const TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Ngày ứng tuyển: '
                                          '${_date(app['createdAt'])}',
                                          style: _metaStyle,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (wide) ...[
                                    const SizedBox(width: 12),
                                    _statusLabel(status),
                                  ],
                                ],
                              ),
                              if (!wide) ...[
                                const SizedBox(height: 14),
                                _statusLabel(status),
                              ],
                            ],
                          );
                        },
                      ),

                      _detailDivider(),

                      _detailSection(
                        'Hồ sơ ứng tuyển',
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F8FC),
                            border: Border.all(
                              color: AppColors.border,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                size: 30,
                                color: AppColors.blue,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    SelectableText(
                                      _read(app['cvTitle']).isEmpty
                                          ? 'Chưa cập nhật'
                                          : _read(app['cvTitle']),
                                      style: const TextStyle(
                                        color: AppColors.navy,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'CV đã gửi nhà tuyển dụng',
                                      style: _metaStyle,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (contact.isNotEmpty) ...[
                        _detailDivider(),
                        _detailSection(
                          'Thông tin ứng viên',
                          _detailGrid([
                            (
                              'Họ và tên',
                              _read(contact['fullName']),
                            ),
                            (
                              'Email',
                              _read(contact['email']),
                            ),
                            (
                              'Điện thoại',
                              _read(contact['phone']),
                            ),
                            (
                              'Nơi làm việc',
                              _read(contact['targetLocation']),
                            ),
                          ]),
                        ),
                      ],

                      _detailDivider(),

                      _detailSection(
                        'Thư giới thiệu',
                        SelectableText(
                          coverLetter.isEmpty
                              ? 'Không có thư giới thiệu.'
                              : coverLetter,
                          style: TextStyle(
                            color: coverLetter.isEmpty
                                ? AppColors.muted
                                : AppColors.navy,
                            fontSize: 14,
                            height: 1.7,
                          ),
                        ),
                      ),

                      _detailDivider(),

                      _detailSection(
                        'Lịch sử ứng tuyển',
                        _detailTimeline(history),
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(
                height: 1,
                color: AppColors.border,
              ),

              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(dialogContext).pop(),
                    style: _filledActionStyle(),
                    child: const Text('Đóng chi tiết'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailSection(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        child,
      ],
    );
  }

  Widget _detailDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Divider(
        height: 1,
        color: AppColors.border,
      ),
    );
  }

  Widget _detailGrid(List<(String, String)> fields) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth >= 480
            ? (box.maxWidth - 24) / 2
            : box.maxWidth;

        return Wrap(
          spacing: 24,
          runSpacing: 20,
          children: [
            for (final field in fields)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(field.$1, style: _metaStyle),
                    const SizedBox(height: 6),
                    SelectableText(
                      field.$2.isEmpty
                          ? 'Chưa cập nhật'
                          : field.$2,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // ==================== TIMELINE ====================

  Widget _detailTimeline(List<dynamic> history) {
    final items = history.whereType<Map>().toList();

    if (items.isEmpty) {
      return const Text(
        'Chưa có lịch sử cập nhật.',
        style: TextStyle(
          color: AppColors.muted,
          fontSize: 14,
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < items.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 22,
                        color: _statusColor(
                          _read(items[i]['status']),
                        ),
                      ),
                      if (i < items.length - 1)
                        Expanded(
                          child: Container(
                            width: 1.5,
                            margin: const EdgeInsets.symmetric(
                              vertical: 4,
                            ),
                            color: AppColors.border,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < items.length - 1 ? 22 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _statuses[_read(items[i]['status'])] ??
                              _read(items[i]['status']),
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _date(items[i]['changedAt']),
                          style: _metaStyle,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ==================== CARD ỨNG TUYỂN ====================

  Widget _card(Map<String, dynamic> app) {
    final status = _read(app['status']);

    final canWithdraw = const {
      'submitted',
      'reviewing',
      'shortlisted',
      'interviewing',
    }.contains(status);

    final canReapply =
        status == 'withdrawn' || status == 'rejected';

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        return Container(
          // Giữ nguyên vị trí và kích thước card ban đầu.
          margin: EdgeInsets.fromLTRB(
            wide ? 20 : 12,
            8,
            wide ? 20 : 12,
            8,
          ),
          padding: EdgeInsets.all(wide ? 20 : 14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _applicationImage(app),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _read(app['jobTitle']),
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _read(app['companyName']),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (wide) ...[
                    const SizedBox(width: 16),
                    _statusLabel(status),
                  ],
                ],
              ),

              if (!wide) ...[
                const SizedBox(height: 12),
                _statusLabel(status),
              ],

              const SizedBox(height: 16),

              Wrap(
                spacing: 24,
                runSpacing: 10,
                children: [
                  _applicationMeta(
                    Icons.calendar_today_outlined,
                    'Ngày nộp: ${_date(app['createdAt'])}',
                  ),
                  _applicationMeta(
                    Icons.description_outlined,
                    'CV: ${_read(app['cvTitle'])}',
                  ),
                ],
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(
                  height: 1,
                  color: AppColors.border,
                ),
              ),

              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (canWithdraw)
                      OutlinedButton(
                        onPressed: () => _withdraw(app),
                        style: _outlineActionStyle(
                          const Color(0xFFB65B65),
                        ),
                        child: const Text('Rút đơn'),
                      ),

                    if (canReapply)
                      OutlinedButton(
                        onPressed: _read(app['jobId']).isEmpty
                            ? null
                            : () => widget.onReapply(
                                  _read(app['jobId']),
                                ),
                        style: _outlineActionStyle(
                          AppColors.blueDark,
                        ),
                        child: const Text('Ứng tuyển lại'),
                      ),

                    FilledButton.icon(
                      onPressed: () => _showDetails(app),
                      style: _filledActionStyle(),
                      icon: const Icon(
                        Icons.visibility_outlined,
                        size: 17,
                      ),
                      label: const Text('Xem chi tiết'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _applicationMeta(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: AppColors.muted,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  // ==================== BỘ LỌC ====================

  Widget _filterTabs() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in _statuses.entries)
          FilterChip(
            label: Text(entry.value),
            selected: _filter == entry.key,
            onSelected: (_) {
              setState(() => _filter = entry.key);
            },
            showCheckmark: true,
            checkmarkColor: Colors.white,
            backgroundColor: Colors.white,
            selectedColor: AppColors.blueDark,
            color: WidgetStateProperty.resolveWith<Color>(
              (states) => states.contains(WidgetState.selected)
                  ? AppColors.blueDark
                  : Colors.white,
            ),
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            selectedShadowColor: Colors.transparent,
            elevation: 0,
            pressElevation: 0,
            side: BorderSide(
              color: _filter == entry.key
                  ? AppColors.blueDark
                  : AppColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            labelStyle: TextStyle(
              color: _filter == entry.key
                  ? Colors.white
                  : AppColors.navy,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
          ),
      ],
    );
  }

  // ==================== TIÊU ĐỀ DANH SÁCH ====================

  Widget _listHeader(int visibleCount) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 650;

        return Padding(
          // Đồng bộ lề với card ứng tuyển.
          padding: EdgeInsets.fromLTRB(
            wide ? 20 : 12,
            20,
            wide ? 20 : 12,
            4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hồ sơ của bạn',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!_loading && _error == null) ...[
                          const SizedBox(height: 5),
                          Text(
                            '$visibleCount hồ sơ',
                            style: _metaStyle,
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (MediaQuery.sizeOf(context).width >= 768)
                    IconButton(
                      tooltip: 'Làm mới dữ liệu',
                      onPressed: _loading ? null : () => _load(),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.muted,
                        side: const BorderSide(
                          color: AppColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              _filterTabs(),
            ],
          ),
        );
      },
    );
  }

  // ==================== GIAO DIỆN CHÍNH ====================

  @override
  Widget build(BuildContext context) {
    final visible = _applications.where((app) {
      return _filter == 'all' ||
          _read(app['status']) == _filter;
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SalioBannerSlot(
            child: CandidatePageBanner(
              imagePath: 'assets/images/applications_banner.jpg',
              eyebrow: 'SALIO  /  HÀNH TRÌNH NGHỀ NGHIỆP',
              title: 'Hành trình ứng tuyển',
              subtitle: 'Theo dõi từng cơ hội, xem tiến trình hồ sơ '
                  'và chuẩn bị cho bước tiếp theo.',
              icon: Icons.mark_email_read_outlined,
              metric: _loading || _error != null
                  ? '—'
                  : '$_total',
              metricLabel: 'Đơn ứng tuyển',
              secondary: _loading
                  ? 'Đang cập nhật hồ sơ...'
                  : _error != null
                      ? 'Không tải được dữ liệu.'
                      : 'Đã tải ${_applications.length}/$_total hồ sơ',
              onRefresh: _load,
            ),
          ),

          // Giữ nguyên kích thước nội dung ban đầu.
          // Không sử dụng Container nền trắng bao ngoài.
          SalioContent(
            maxWidth: 1200,
            padding: const EdgeInsets.fromLTRB(
              20, 18, 20, 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader(visible.length),

                const SizedBox(height: 10),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(38),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_error != null && _applications.isEmpty)
                  _empty(_error!)
                else if (visible.isEmpty)
                  _empty(
                    _applications.isEmpty
                        ? 'Bạn chưa có đơn ứng tuyển nào.'
                        : 'Chưa có đơn phù hợp trong các trang đã tải.',
                  )
                else ...[
                  for (final app in visible) _card(app),
                  const SizedBox(height: 10),
                ],

                if (_error != null && _applications.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),

                if (!_loading && _page < _totalPages)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: OutlinedButton.icon(
                        onPressed: _loadingMore
                            ? null
                            : () => _load(more: true),
                        style: _outlineActionStyle(
                          AppColors.blueDark,
                        ),
                        icon: _loadingMore
                            ? const SizedBox(
                                height: 17,
                                width: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.expand_more),
                        label: const Text('Tải thêm đơn'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TRẠNG THÁI TRỐNG ====================

  Widget _empty(String text) {
    return Padding(
      padding: const EdgeInsets.all(35),
      child: Column(
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 46,
            color: AppColors.muted,
          ),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
