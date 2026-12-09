import 'package:flutter/material.dart';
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

  // Dialog cuộn trong Navigator nội dung: navbar chính không bị thay thế.
  void _showDetails(Map<String, dynamic> app) {
    final history = app['statusHistory'] is List ? app['statusHistory'] as List : <dynamic>[];
    final rawContact = app['contactSnapshot'];
    final contact = rawContact is Map ? Map<String, dynamic>.from(rawContact) : <String, dynamic>{};
    final status = _read(app['status']);
    final color = _statusColor(status);
    final coverLetter = _read(app['coverLetter']);
    showDialog<void>(context: context, useRootNavigator: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(width: 840, child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(22, 14, 14, 12), child: Row(children: [
            const Icon(Icons.description_outlined, color: AppColors.blue), const SizedBox(width: 10),
            const Expanded(child: Text('Chi tiết đơn ứng tuyển', style: TextStyle(color: AppColors.navy, fontSize: 20, fontWeight: FontWeight.w800))),
            IconButton(tooltip: 'Đóng', onPressed: () => Navigator.of(dialogContext).pop(), icon: const Icon(Icons.close_rounded)),
          ])),
          const Divider(height: 1, color: AppColors.border),
          Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFDCEBFC), Color(0xFFE5DFF8)]), borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('SALIO  /  HỒ SƠ ĐÃ GỬI', style: TextStyle(color: AppColors.blueDark, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10), Text(_read(app['jobTitle']), style: const TextStyle(color: AppColors.navy, fontSize: 25, fontWeight: FontWeight.w800, height: 1.25)),
                const SizedBox(height: 6), Text(_read(app['companyName']), style: const TextStyle(color: AppColors.muted, fontSize: 14)),
                const SizedBox(height: 14), Wrap(spacing: 10, runSpacing: 8, children: [
                  _detailPill(Icons.schedule_outlined, 'Nộp: ${_date(app['createdAt'])}', AppColors.blueDark),
                  _detailPill(Icons.flag_outlined, _statuses[status] ?? status, color),
                ]),
              ])),
            const SizedBox(height: 16),
            _detailSection(Icons.description_outlined, 'Hồ sơ ứng tuyển', _detailGrid([
              ('CV đã gửi', _read(app['cvTitle'])), ('Ngày nộp', _date(app['createdAt'])),
            ])),
            if (contact.isNotEmpty) ...[
              const SizedBox(height: 14),
              _detailSection(Icons.badge_outlined, 'Thông tin đã gửi nhà tuyển dụng', _detailGrid([
                ('Họ và tên', _read(contact['fullName'])), ('Email', _read(contact['email'])),
                ('Điện thoại', _read(contact['phone'])), ('Nơi làm việc', _read(contact['targetLocation'])),
              ])),
            ],
            const SizedBox(height: 14),
            _detailSection(Icons.mail_outline_rounded, 'Thư giới thiệu', SelectableText(
              coverLetter.isEmpty ? 'Không có thư giới thiệu.' : coverLetter,
              style: const TextStyle(color: AppColors.navy, height: 1.65))),
            const SizedBox(height: 14),
            _detailSection(Icons.history_rounded, 'Tiến trình xử lý', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (history.isEmpty) const Text('Chưa có lịch sử cập nhật.')
              else for (final raw in history) if (raw is Map)
                Padding(padding: const EdgeInsets.only(bottom: 13), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 35, height: 35, decoration: BoxDecoration(color: const Color(0xFFE4ECFC), borderRadius: BorderRadius.circular(11)),
                    child: Icon(Icons.check_circle_outline, color: _statusColor(_read(raw['status'])), size: 20)),
                  const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_statuses[_read(raw['status'])] ?? _read(raw['status']), style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4), Text(_date(raw['changedAt']), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                  ])),
                ])),
            ])),
          ]))),
          const Divider(height: 1, color: AppColors.border),
          Padding(padding: const EdgeInsets.all(14), child: Align(alignment: Alignment.centerRight,
            child: FilledButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Đóng chi tiết')))),
        ])),
      ),
    );
  }

  Widget _detailPill(IconData icon, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), borderRadius: BorderRadius.circular(24)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 16, color: color), const SizedBox(width: 7), Flexible(child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)))]),
  );

  Widget _detailSection(IconData icon, String title, Widget child) => Container(
    padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFE9E4FA), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: AppColors.blueDark, size: 20)), const SizedBox(width: 10), Expanded(child: Text(title, style: const TextStyle(color: AppColors.navy, fontSize: 16, fontWeight: FontWeight.w800)))]),
      const SizedBox(height: 15), child,
    ]),
  );

  Widget _detailGrid(List<(String, String)> fields) => LayoutBuilder(builder: (context, box) {
    final width = box.maxWidth >= 480 ? (box.maxWidth - 12) / 2 : box.maxWidth;
    return Wrap(spacing: 12, runSpacing: 12, children: [for (final f in fields)
      SizedBox(width: width, child: Container(width: double.infinity, padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFFF3F6FD), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(f.$1, style: const TextStyle(color: AppColors.muted, fontSize: 12)), const SizedBox(height: 6),
        SelectableText(f.$2.isEmpty ? 'Chưa cập nhật' : f.$2, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700, height: 1.4)),
      ]))),
    ]);
  });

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
        child: IntrinsicHeight(child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: color),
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
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
                          onPressed: () => _showDetails(app),
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('Xem chi tiết'),
                        ),
                        if (canWithdraw)
                          TextButton.icon(
                            style: TextButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
                            onPressed: () => _withdraw(app),
                            icon: const Icon(Icons.undo_rounded, size: 17),
                            label: const Text('Rút đơn'),
                          ),

                        if (status == 'withdrawn' || status == 'rejected')
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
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
        )),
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
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SalioBannerSlot(child: CandidatePageBanner(
                    imagePath: 'assets/images/applications_banner.jpg',
                    eyebrow: 'SALIO  /  HÀNH TRÌNH NGHỀ NGHIỆP',
                    title: 'Hành trình ứng tuyển',
                    subtitle: 'Theo dõi từng cơ hội, xem tiến trình hồ sơ và chuẩn bị cho bước tiếp theo.',
                    icon: Icons.mark_email_read_outlined,
                    metric: _loading || _error != null ? '—' : '$_total',
                    metricLabel: 'Đơn ứng tuyển',
                    secondary: _loading ? 'Đang cập nhật hồ sơ...' : _error != null ? 'Không tải được dữ liệu.' : 'Đã tải ${_applications.length}/$_total hồ sơ',
                    onRefresh: _load,
                  )),

          Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 24), child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  
                  Row(children: [
                    const Expanded(child: Text('Hồ sơ của bạn', style: TextStyle(color: AppColors.navy, fontSize: 20, fontWeight: FontWeight.w800))),
                    if (!_loading && _error == null) Flexible(child: Text('${visible.length} hồ sơ trong các trang đã tải', textAlign: TextAlign.end, style: const TextStyle(color: AppColors.muted, fontSize: 12))),
                  ]),
                  const SizedBox(height: 12),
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
          )),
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
