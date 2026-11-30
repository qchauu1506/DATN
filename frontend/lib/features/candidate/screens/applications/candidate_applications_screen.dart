import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/candidate_api.dart';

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
        query: {'page': '$nextPage', 'limit': '10'},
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
        _total = _number(pagination['total'], _applications.length);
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
          'Đơn đã rút không thể tiếp tục '
          'quy trình tuyển dụng.',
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
      await _api.patch('/api/applications/me/$id/withdraw', {});

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rút đơn ứng tuyển thành công.')),
      );

      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  void _showDetails(Map<String, dynamic> app) {
    final history = app['statusHistory'] is List
        ? app['statusHistory'] as List
        : <dynamic>[];

    final contactRaw = app['contactSnapshot'];
    final contact = contactRaw is Map
        ? Map<String, dynamic>.from(contactRaw)
        : <String, dynamic>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.80,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chi tiết đơn ứng tuyển',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                _read(app['jobTitle']),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.blueDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _read(app['companyName']),
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              _detail('CV đã gửi', _read(app['cvTitle'])),

              if (contact.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Thông tin đã gửi nhà tuyển dụng',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 14),
                _detail('Họ và tên', _read(contact['fullName'])),
                _detail('Email', _read(contact['email'])),
                _detail('Điện thoại', _read(contact['phone'])),
                _detail('Nơi làm việc', _read(contact['targetLocation'])),
                const SizedBox(height: 15),
              ],

              _detail('Ngày nộp', _date(app['createdAt'])),
              _detail(
                'Trạng thái',
                _statuses[_read(app['status'])] ?? _read(app['status']),
              ),
              const SizedBox(height: 17),
              const Text(
                'Thư giới thiệu',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                _read(app['coverLetter']).isEmpty
                    ? 'Không có thư giới thiệu.'
                    : _read(app['coverLetter']),
                style: const TextStyle(color: AppColors.muted, height: 1.7),
              ),
              const SizedBox(height: 26),
              const Text(
                'Tiến trình xử lý',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 14),
              if (history.isEmpty)
                const Text('Chưa có lịch sử cập nhật.')
              else
                for (final raw in history)
                  if (raw is Map)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            color: AppColors.blue,
                            size: 21,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _statuses[_read(raw['status'])] ??
                                      _read(raw['status']),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                                Text(
                                  _date(raw['changedAt']),
                                  style: const TextStyle(
                                    color: AppColors.muted,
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
        ),
      ),
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'Chưa cập nhật' : value,
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> app) {
    final status = _read(app['status']);
    final color = _statusColor(status);
    final canWithdraw = const {
      'submitted',
      'reviewing',
      'shortlisted',
      'interviewing',
    }.contains(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(21),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Row(
          children: [
            Container(width: 5, height: 190, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            _read(app['jobTitle']),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: color.withValues(alpha: 0.09),
                          side: BorderSide.none,
                          label: Text(
                            _statuses[status] ?? status,
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      _read(app['companyName']),
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 15),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        Text(
                          'Nộp: ${_date(app['createdAt'])}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'CV: ${_read(app['cvTitle'])}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _showDetails(app),
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('Xem chi tiết'),
                        ),
                        if (canWithdraw)
                          TextButton.icon(
                            onPressed: () => _withdraw(app),
                            icon: const Icon(Icons.undo_rounded, size: 17),
                            label: const Text('Rút đơn'),
                          ),

                        if (status == 'withdrawn' || status == 'rejected')
                          FilledButton.tonalIcon(
                            onPressed: _read(app['jobId']).isEmpty
                                ? null
                                : () {
                                    widget.onReapply(_read(app['jobId']));
                                  },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Ứng tuyển lại'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _applications.where((app) {
      return _filter == 'all' || _read(app['status']) == _filter;
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 950),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hành trình ứng tuyển',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Theo dõi từng cơ hội bạn đã gửi hồ sơ.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(23),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF315FC0), Color(0xFF85AAE8)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.mark_email_read_outlined,
                          color: Colors.white,
                          size: 39,
                        ),
                        const SizedBox(width: 17),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$_total đơn ứng tuyển',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Text(
                                'Dữ liệu từ tài khoản của bạn',
                                style: TextStyle(color: Color(0xFFE5EFFF)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 21),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _statuses.entries.map((e) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: _filter == e.key,
                            onSelected: (_) {
                              setState(() => _filter = e.key);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_loading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(38),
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
                  else
                    for (final app in visible) _card(app),
                  if (_error != null && _applications.isNotEmpty)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  if (!_loading && _page < _totalPages)
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: _loadingMore
                            ? null
                            : () => _load(more: true),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(35),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, size: 46, color: AppColors.blue),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Làm mới')),
        ],
      ),
    );
  }
}
