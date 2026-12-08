import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../reports/report_violation_button.dart';

class _ReviewsApi {
  final String companyId;
  final String? token;
  const _ReviewsApi(this.companyId, this.token);

  Future<Map<String, dynamic>> request({
    bool mine = false,
    int page = 1,
    Map<String, dynamic>? body,
  }) async {
    final base = ApiConfig.uri(
      '/api/company-media/reviews/${Uri.encodeComponent(companyId)}${mine ? '/mine' : ''}',
    );
    final uri = mine
        ? base
        : base.replace(queryParameters: {'page': '$page', 'limit': '5'});
    final headers = <String, String>{
      'Accept': 'application/json',
      if (mine && token != null) 'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };
    final response =
        await (body == null
                ? http.get(uri, headers: headers)
                : http.put(uri, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 25));
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        json is! Map ||
        json['success'] == false ||
        json['data'] is! Map) {
      throw Exception(
        json is Map
            ? json['message'] ?? 'Không xử lý được đánh giá.'
            : 'Phản hồi không hợp lệ.',
      );
    }
    return Map<String, dynamic>.from(json['data'] as Map);
  }
}

class CompanyReviewsPanel extends StatefulWidget {
  final String companyId;
  // Chỉ truyền token nếu là Candidate. Backend vẫn kiểm tra vai trò.
  final String? candidateToken;
  // Chỉ truyền token khi đang xem hồ sơ của chính công ty.
  final String? ownerToken;
  const CompanyReviewsPanel({
    super.key,
    required this.companyId,
    this.candidateToken,
    this.ownerToken,
  });

  @override
  State<CompanyReviewsPanel> createState() => _CompanyReviewsPanelState();
}

class _CompanyReviewsPanelState extends State<CompanyReviewsPanel> {
  late Future<Map<String, dynamic>> _future;
  int _page = 1;
  bool _opening = false;
  _ReviewsApi get _api => _ReviewsApi(widget.companyId, widget.candidateToken);

  @override
  void initState() {
    super.initState();
    _future = _api.request();
  }

  @override
  void didUpdateWidget(covariant CompanyReviewsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.companyId != widget.companyId ||
        oldWidget.candidateToken != widget.candidateToken) {
      _page = 1;
      _future = _api.request();
    }
  }

  void _reload([int page = 1]) {
    setState(() {
      _page = page;
      _future = _api.request(page: page);
    });
  }

  Future<void> _edit() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final data = await _api.request(mine: true);
      if (!mounted) return;
      final raw = data['review'];
      final mine = raw is Map ? Map<String, dynamic>.from(raw) : null;
      if (mine?['status'] == 'hidden') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đánh giá của bạn đang bị Admin ẩn.')),
        );
        return;
      }
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ReviewEditor(api: _api, mine: mine),
      );
      if (!mounted || saved != true) return;
      _reload();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã lưu đánh giá của bạn.')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  int _int(dynamic v) => int.tryParse('$v') ?? 0;
  String _date(dynamic v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Widget _stars(int rating, {double size = 18}) => Wrap(
    spacing: 2,
    children: List.generate(
      5,
      (i) => Icon(
        i < rating ? Icons.star_rounded : Icons.star_border_rounded,
        color: const Color(0xFFDFA637),
        size: size,
      ),
    ),
  );

  Widget _summary(Map<String, dynamic> data) {
    final total = _int(data['count']);
    final average = double.tryParse('${data['average']}') ?? 0;
    final distribution = data['distribution'] is Map
        ? data['distribution'] as Map
        : <String, dynamic>{};
    final score = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          total == 0 ? '—' : '${average.toStringAsFixed(1)}/5',
          style: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 6),
        _stars(average.round(), size: 24),
        const SizedBox(height: 6),
        Text('$total đánh giá', style: const TextStyle(color: AppColors.muted)),
      ],
    );
    final bars = Column(
      children: [
        for (int n = 5; n >= 1; n--)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  child: Text('$n', textAlign: TextAlign.center),
                ),
                const Icon(
                  Icons.star_rounded,
                  color: Color(0xFFDFA637),
                  size: 17,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 9,
                      value: total == 0
                          ? 0.0
                          : (_int(distribution['$n']) / total)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                      backgroundColor: AppColors.border,
                      color: const Color(0xFFE5AD43),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${_int(distribution['$n'])}',
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 480
          ? Row(
              children: [
                Expanded(flex: 2, child: score),
                const SizedBox(width: 24),
                Expanded(flex: 3, child: bars),
              ],
            )
          : Column(children: [score, const SizedBox(height: 18), bars]),
    );
  }

  Widget _review(Map review) {
    final comment = review['comment']?.toString() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: AppColors.lightBlue,
                child: Icon(Icons.person_outline, color: AppColors.blue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ứng viên',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _date(review['updatedAt'] ?? review['createdAt']),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          _stars(_int(review['rating'])),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              style: const TextStyle(color: AppColors.navy, height: 1.6),
            ),
          ],
          if ((widget.ownerToken ?? '').isNotEmpty &&
              (review['id']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: ReportViolationButton(
                accessToken: widget.ownerToken!,
                role: 'recruiter',
                targetType: 'company_review',
                targetId: review['id'].toString(),
                targetTitle: 'Đánh giá ${_int(review['rating'])}/5 sao',
                label: 'Báo cáo đánh giá',
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.star_outline_rounded, color: AppColors.blue),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Đánh giá về công ty',
                style: TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tải lại đánh giá',
              onPressed: () => _reload(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done)
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            if (snap.hasError || !snap.hasData)
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Không tải được đánh giá: ${snap.error ?? ''}'),
                  TextButton(
                    onPressed: () => _reload(_page),
                    child: const Text('Thử lại'),
                  ),
                ],
              );
            final data = snap.data!;
            final reviews = data['reviews'] is List
                ? (data['reviews'] as List).whereType<Map>()
                : <Map>[];
            final pagination = data['pagination'];
            final pages = pagination is Map
                ? _int(pagination['totalPages'])
                : 0;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summary(data),
                const SizedBox(height: 16),
                if (widget.candidateToken != null &&
                    widget.candidateToken!.isNotEmpty) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _opening ? null : _edit,
                      icon: const Icon(Icons.rate_review_outlined),
                      label: Text(
                        _opening
                            ? 'Đang tải...'
                            : 'Viết hoặc chỉnh sửa đánh giá',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Nhận xét được hiển thị ẩn danh. Vui lòng chia sẻ trải nghiệm thực tế, không đăng thông tin cá nhân.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
                const Divider(height: 28),
                if (reviews.isEmpty)
                  const Text(
                    'Chưa có đánh giá hiển thị.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                for (final review in reviews) _review(review),
                if (pages > 1 || _page > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Trang trước',
                        onPressed: _page > 1 ? () => _reload(_page - 1) : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('Trang $_page/${pages < 1 ? 1 : pages}'),
                      IconButton(
                        tooltip: 'Trang sau',
                        onPressed: _page < pages
                            ? () => _reload(_page + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _ReviewEditor extends StatefulWidget {
  final _ReviewsApi api;
  final Map<String, dynamic>? mine;
  const _ReviewEditor({required this.api, this.mine});
  @override
  State<_ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<_ReviewEditor> {
  late final TextEditingController _comment;
  late int _rating;
  bool _saving = false;
  String? _error;
  static const _labels = [
    '',
    'Rất không hài lòng',
    'Chưa hài lòng',
    'Bình thường',
    'Hài lòng',
    'Rất hài lòng',
  ];

  @override
  void initState() {
    super.initState();
    _comment = TextEditingController(
      text: widget.mine?['comment']?.toString() ?? '',
    );
    _rating = (int.tryParse('${widget.mine?['rating']}') ?? 0)
        .clamp(0, 5)
        .toInt();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _rating < 1) return;
    if (_comment.text.trim().length > 1500) {
      setState(() => _error = 'Nhận xét tối đa 1500 ký tự.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.request(
        mine: true,
        body: {'rating': _rating, 'comment': _comment.text.trim()},
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.mine == null ? 'Chia sẻ trải nghiệm' : 'Chỉnh sửa đánh giá',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    tooltip: '${i + 1} sao',
                    onPressed: _saving
                        ? null
                        : () => setState(() => _rating = i + 1),
                    icon: Icon(
                      i < _rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFDFA637),
                      size: 30,
                    ),
                  ),
                ),
              ),
              Text(
                _rating == 0 ? 'Chọn số sao' : _labels[_rating],
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _comment,
                enabled: !_saving,
                maxLength: 1500,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Nhận xét (không bắt buộc)',
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving || _rating == 0 ? null : _save,
          child: Text(_saving ? 'Đang lưu...' : 'Lưu đánh giá'),
        ),
      ],
    ),
  );
}
