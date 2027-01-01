import 'package:flutter/material.dart';
import '../../../../core/widgets/salio_banner.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/candidate_api.dart';
import '../../widgets/candidate_page_banner.dart';
import 'candidate_interview_response_actions.dart';
import 'candidate_interview_invitation_card.dart';

class CandidateInterviewsScreen extends StatefulWidget {
  final String accessToken;

  const CandidateInterviewsScreen({super.key, required this.accessToken});

  @override
  State<CandidateInterviewsScreen> createState() =>
      _CandidateInterviewsScreenState();
}

class _CandidateInterviewsScreenState extends State<CandidateInterviewsScreen> {
  late final CandidateApi _api;

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _api = CandidateApi(widget.accessToken);
    _load();
  }

  String _read(dynamic value) => value?.toString() ?? '';

  Map<String, dynamic> _detail(Map<String, dynamic> item) {
    final raw = item['interview'];
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  DateTime? _time(Map<String, dynamic> item) {
    return DateTime.tryParse(_read(_detail(item)['scheduledAt']))?.toLocal();
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Chưa cập nhật';

    String two(int n) => n.toString().padLeft(2, '0');

    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  String _formatTime(DateTime? date) {
    if (date == null) return '--:--';

    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.hour)}:${two(date.minute)}';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'scheduled':
        return 'Đã lên lịch';
      case 'completed':
        return 'Hoàn thành';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status.isEmpty ? 'Chưa cập nhật' : status;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final json = await _api.get('/api/interviews/me');
      final data = json['data'];

      if (data is! Map || data['interviews'] is! List) {
        throw const FormatException('Không tìm thấy dữ liệu lịch phỏng vấn.');
      }

      final items = (data['interviews'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      items.sort((a, b) {
        final first = _time(a);
        final second = _time(b);

        if (first == null) return 1;
        if (second == null) return -1;
        return first.compareTo(second);
      });

      if (!mounted) return;
      setState(() => _items = items);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _copyLink(String link) async {
    await Clipboard.setData(ClipboardData(text: link));

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép liên kết phỏng vấn.')),
    );
  }

  Widget _interviewCard(Map<String, dynamic> item) {
    final info = _detail(item);
    final date = _time(item);
    final mode = _read(info['mode']);
    final online = mode == 'online';

    final status = _read(info['status']);
    final location = online
        ? _read(info['meetingUrl'])
        : _read(info['address']);

    final color = status == 'cancelled'
        ? const Color(0xFFB55F65)
        : status == 'completed'
        ? const Color(0xFF298F77)
        : AppColors.blue;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 60,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Text(
                    date == null ? '--' : '${date.day}'.padLeft(2, '0'),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                    ),
                  ),
                  Text(
                    date == null ? '--' : 'Tháng ${date.month}',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _read(item['jobTitle']),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _read(item['companyName']),
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip(_statusLabel(status), color),
                      _chip(
                        online ? 'Trực tuyến' : 'Trực tiếp',
                        AppColors.blue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _info(
                    Icons.schedule_rounded,
                    '${_formatTime(date)} · '
                    '${_formatDate(date)}',
                  ),
                  const SizedBox(height: 8),
                  _info(
                    online
                        ? Icons.videocam_outlined
                        : Icons.location_on_outlined,
                    location.isEmpty ? 'Chưa cập nhật địa điểm' : location,
                  ),
                  const SizedBox(height: 8),
                  _info(
                    Icons.hourglass_bottom_rounded,
                    '${_read(info['durationMinutes'])} phút',
                  ),
                  if (_read(info['note']).isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Ghi chú: ${_read(info['note'])}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ],
                  if (online &&
                      location.isNotEmpty &&
                      status != 'cancelled') ...[
                    const SizedBox(height: 11),
                    OutlinedButton.icon(
                      onPressed: () => _copyLink(location),
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: const Text('Sao chép link họp'),
                    ),
                  ],

                  if (status == 'scheduled') ...[
                    const SizedBox(height: 15),

                    if (status == 'scheduled' &&
                        _read(
                          item['applicationId'] ?? item['id'],
                        ).isNotEmpty) ...[
                      const SizedBox(height: 12),

                      CandidateInterviewInvitationCard(
                        accessToken: widget.accessToken,
                        applicationId: _read(
                          item['applicationId'] ?? item['id'],
                        ),
                      ),

                      const SizedBox(height: 12),
                    ],

                    CandidateInterviewResponseActions(
                      key: ValueKey(
                        'response_'
                        '${_read(item['applicationId'] ?? item['id'])}_'
                        '${_read(info['scheduledAt'])}_'
                        '${_read(info['updatedAt'])}_'
                        '${_read(info['mode'])}',
                      ),
                      accessToken: widget.accessToken,
                      applicationId: _read(item['applicationId'] ?? item['id']),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _info(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.blue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _group(String title, IconData icon, List<Map<String, dynamic>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.blue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$title (${items.length})',
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 25),
            child: Text(
              'Chưa có lịch phỏng vấn trong nhóm này.',
              style: TextStyle(color: AppColors.muted),
            ),
          )
        else
          for (final item in items) _interviewCard(item),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final upcoming = _items.where((item) {
      final info = _detail(item);
      final date = _time(item);
      return _read(info['status']) == 'scheduled' &&
          date != null &&
          !date.isBefore(now);
    }).toList();

    final other = _items.where((item) => !upcoming.contains(item)).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          SalioBannerSlot(
            child: CandidatePageBanner(
              imagePath: 'assets/images/interviews_banner.jpg',
              eyebrow: 'SALIO  /  LỊCH HẸN CỦA BẠN',
              title: 'Lịch phỏng vấn',
              subtitle:
                  'Quản lý cuộc hẹn, đọc thư mời và phản hồi lịch trực tiếp với nhà tuyển dụng.',
              icon: Icons.event_available_rounded,
              metric: _loading || _error != null ? '—' : '${upcoming.length}',
              metricLabel: 'Lịch sắp tới',
              secondary: _loading
                  ? 'Đang tải lịch...'
                  : _error != null
                  ? 'Không tải được lịch.'
                  : upcoming.isEmpty
                  ? 'Chưa có lịch sắp tới'
                  : 'Gần nhất: ${_formatDate(_time(upcoming.first))} · ${_formatTime(_time(upcoming.first))}',
              onRefresh: _load,
            ),
          ),

          SalioContent(
            maxWidth: 1160,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_loading && _error == null)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 14,
                      children: [
                        _summary(
                          Icons.event_available_outlined,
                          'Sắp tới',
                          upcoming.length,
                          AppColors.blue,
                        ),
                        _summary(
                          Icons.check_circle_outline,
                          'Hoàn thành',
                          _items
                              .where(
                                (i) =>
                                    _read(_detail(i)['status']) == 'completed',
                              )
                              .length,
                          AppColors.green,
                        ),
                        _summary(
                          Icons.event_busy_outlined,
                          'Đã hủy',
                          _items
                              .where(
                                (i) =>
                                    _read(_detail(i)['status']) == 'cancelled',
                              )
                              .length,
                          const Color(0xFFB55F65),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 26),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null)
                  _errorView()
                else ...[
                  _group('Sắp diễn ra', Icons.upcoming_rounded, upcoming),
                  const SizedBox(height: 23),
                  _group(
                    'Lịch sử và lịch đã qua',
                    Icons.history_rounded,
                    other,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(IconData icon, String label, int count, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color),
      ),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    ],
  );

  Widget _errorView() {
    return Center(
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42, color: AppColors.blue),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}
