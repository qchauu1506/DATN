import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import 'ai_api.dart';
import 'ai_widgets.dart';

// ==========================================
// 1. INTERVIEW PREPARATION SCREEN
// ==========================================

class InterviewPreparationScreen extends StatefulWidget {
  const InterviewPreparationScreen({
    super.key,
    required this.token,
    required this.applicationId,
    required this.jobTitle,
    this.candidateName = '',
    this.cvName = '',
  });

  final String token;
  final String applicationId;
  final String jobTitle;
  final String candidateName;
  final String cvName;

  @override
  State<InterviewPreparationScreen> createState() =>
      _InterviewPreparationScreenState();
}

class _InterviewPreparationScreenState
    extends State<InterviewPreparationScreen> {
  late final AiApi _api;

  Map<String, dynamic>? _data;

  bool _loading = true;
  bool _busy = false;
  bool _cached = false;

  String? _error;

  @override
  void initState() {
    super.initState();

    _api = AiApi(widget.token);

    _loadLatest();
  }

  // ========================================
  // 2. LOAD LATEST SAVED PREPARATION
  // ========================================

  Future<void> _loadLatest() async {
    if (_busy) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await _api.getPreparationHistory(
        applicationId: widget.applicationId,
        page: 1,
        limit: 1,
      );

      final items = aiMapList(response['data']);

      Map<String, dynamic>? data;

      if (items.isNotEmpty) {
        final id = aiText(items.first['id']);

        if (id.isEmpty) {
          throw const FormatException('Mã bộ câu hỏi không hợp lệ.');
        }

        final detail = await _api.getInterviewDetail(id);

        data = aiMap(detail['data']);

        validatePreparationData(data);
      }

      if (!mounted) return;

      setState(() {
        _data = data;
        _cached = data != null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // ========================================
  // 3. GENERATE QUESTIONS
  // ========================================

  Future<void> _generate({bool forceNew = false}) async {
    if (_busy || _loading) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (forceNew) {
        final confirmed = await confirmNewAiQuestions(
          context,
          unfinished: false,
        );

        if (!mounted || !confirmed) return;
      }

      if (!mounted) return;

      final response = await _api.startPreparation(
        applicationId: widget.applicationId,
        forceNew: forceNew,
        consent: true,
      );

      final data = aiMap(response['data']);

      validatePreparationData(data);

      if (!mounted) return;

      setState(() {
        _data = data;
        _cached = response['cached'] == true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã chuẩn bị bộ câu hỏi phỏng vấn.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ========================================
  // 4. OPEN HISTORY
  // ========================================

  Future<void> _openHistory() async {
    if (_busy || _loading) return;

    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => InterviewPreparationHistoryScreen(
          token: widget.token,
          applicationId: widget.applicationId,
          jobTitle: widget.jobTitle,
        ),
      ),
    );

    if (!mounted || selected == null) return;

    setState(() {
      _data = selected;
      _cached = true;
      _error = null;
    });
  }

  // ========================================
  // 5. APPLICATION INFORMATION
  // ========================================

  Widget _informationRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            label,

            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),

          const SizedBox(height: 6),

          Text(
            value,

            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInformation() {
    final cvName = aiText(
      _data?['cvName'],
      fallback: widget.cvName.isEmpty ? 'CV từ hồ sơ ứng tuyển' : widget.cvName,
    );

    return AiCard(
      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const AiSectionTitle(title: 'Thông tin phỏng vấn'),

          const SizedBox(height: 8),

          if (widget.candidateName.trim().isNotEmpty) ...[
            _informationRow('Ứng viên', widget.candidateName),

            const Divider(color: AppColors.border),
          ],

          _informationRow('Vị trí tuyển dụng', widget.jobTitle),

          const Divider(color: AppColors.border),

          _informationRow('Hồ sơ tham chiếu', cvName),

          const Divider(color: AppColors.border),

          const SizedBox(height: 16),

          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Số câu hỏi',

                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),

                    SizedBox(height: 8),

                    Text(
                      '05 câu',

                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Nội dung',

                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),

                    SizedBox(height: 8),

                    Text(
                      'Theo JD và CV',

                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          FilledButton(
            onPressed: _busy || _loading ? null : () => _generate(),

            child: Text(
              _busy
                  ? 'Đang chuẩn bị...'
                  : _data == null
                  ? 'Chuẩn bị bộ câu hỏi'
                  : 'Lấy bộ câu hỏi phù hợp',
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Nội dung được xây dựng dựa trên '
            'yêu cầu công việc và hồ sơ ứng viên.',

            textAlign: TextAlign.center,

            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }

  // ========================================
  // 6. BUILD SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(
          title: const Text('Chuẩn bị phỏng vấn'),

          actions: [
            TextButton(
              onPressed: _busy || _loading ? null : _openHistory,

              child: const Text('Lịch sử'),
            ),

            const SizedBox(width: 8),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            const AiCareerBanner(
              eyebrow: 'TUYỂN DỤNG HIỆU QUẢ',

              title:
                  'Chuẩn bị cho cuộc '
                  'phỏng vấn chất lượng',

              description:
                  'Xây dựng nội dung trao đổi '
                  'phù hợp với từng hồ sơ ứng viên.',

              imagePath:
                  'assets/images/career/'
                  'preparation_banner.jpg',
            ),

            const SizedBox(height: 20),

            _buildInformation(),

            if (_loading) ...[
              const SizedBox(height: 20),

              const AiLoadingState(title: 'Đang tải nội dung'),
            ],

            if (_busy) ...[
              const SizedBox(height: 20),

              const AiLoadingState(title: 'Đang chuẩn bị bộ câu hỏi'),
            ],

            if (_error != null) ...[
              const SizedBox(height: 16),

              AiErrorState(
                message: _error!,
                onRetry: _busy || _loading ? null : _loadLatest,
              ),
            ],

            if (_data != null) ...[
              const SizedBox(height: 24),

              InterviewPreparationContent(
                key: ValueKey(_data!['id']),

                data: _data!,
                cached: _cached,
              ),

              const SizedBox(height: 16),

              OutlinedButton(
                onPressed: _busy || _loading
                    ? null
                    : () => _generate(forceNew: true),

                child: const Text('Tạo bộ câu hỏi mới'),
              ),
            ],

            const SizedBox(height: 24),

            const Text(
              aiDisclaimer,

              textAlign: TextAlign.center,

              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.6,
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 7. VALIDATE PREPARATION DATA
// ==========================================

void validatePreparationData(Map<String, dynamic> data) {
  final questions = aiMapList(data['questions']);

  if (aiText(data['id']).isEmpty ||
      data['type'] != 'preparation' ||
      data['status'] != 'completed' ||
      questions.length != 5) {
    throw const FormatException('Dữ liệu bộ câu hỏi không hợp lệ.');
  }

  for (var i = 0; i < 5; i++) {
    final question = questions[i];

    if (question['questionNo'] != i + 1 ||
        aiText(question['question']).isEmpty ||
        aiText(question['focus']).isEmpty ||
        aiStringList(question['expectedPoints']).isEmpty ||
        aiText(question['suggestedAnswer']).isEmpty) {
      throw const FormatException('Nội dung câu hỏi chưa đầy đủ.');
    }
  }
}

// ==========================================
// 8. PREPARATION CONTENT
// ==========================================

class InterviewPreparationContent extends StatelessWidget {
  const InterviewPreparationContent({
    super.key,
    required this.data,
    this.cached = false,
  });

  final Map<String, dynamic> data;
  final bool cached;

  @override
  Widget build(BuildContext context) {
    final questions = aiMapList(data['questions']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        AiCard(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'NỘI DUNG PHỎNG VẤN',

                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                aiText(data['jobTitle']),

                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                '5 câu hỏi',

                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),

              const SizedBox(height: 8),

              Text(
                'Ngày tạo: '
                '${aiFormatDate(data['createdAt'])}',

                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        for (var i = 0; i < questions.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),

            child: PreparationQuestionCard(
              key: ValueKey('${data['id']}-$i'),

              question: questions[i],
              initiallyExpanded: i == 0,
            ),
          ),
      ],
    );
  }
}

// ==========================================
// 9. QUESTION CARD
// ==========================================

class PreparationQuestionCard extends StatelessWidget {
  const PreparationQuestionCard({
    super.key,
    required this.question,
    this.initiallyExpanded = false,
  });

  final Map<String, dynamic> question;
  final bool initiallyExpanded;

  Widget _section(String title, Widget content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            title,

            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          content,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final number = aiText(question['questionNo']?.toString()).padLeft(2, '0');

    return AiCard(
      padding: EdgeInsets.zero,

      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),

        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,

          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),

          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),

          expandedAlignment: Alignment.centerLeft,

          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,

          iconColor: AppColors.muted,
          collapsedIconColor: AppColors.muted,

          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                'CÂU HỎI $number',

                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                aiText(question['question']),

                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          children: [
            const Divider(color: AppColors.border),

            const SizedBox(height: 12),

            _section(
              'Trọng tâm đánh giá',

              Text(
                aiText(question['focus']),

                style: const TextStyle(color: AppColors.navy, height: 1.7),
              ),
            ),

            _section(
              'Tiêu chí cần quan sát',

              AiBulletList(
                items: aiStringList(question['expectedPoints']),

                color: AppColors.navy,
              ),
            ),

            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: AppColors.lightBlue,

                borderRadius: BorderRadius.circular(12),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  const Text(
                    'Gợi ý câu trả lời',

                    style: TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 10),

                  SelectableText(
                    aiText(question['suggestedAnswer']),

                    style: const TextStyle(
                      color: AppColors.navy,
                      height: 1.7,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 10. PREPARATION HISTORY
// ==========================================

class InterviewPreparationHistoryScreen extends StatefulWidget {
  const InterviewPreparationHistoryScreen({
    super.key,
    required this.token,
    required this.applicationId,
    required this.jobTitle,
  });

  final String token;
  final String applicationId;
  final String jobTitle;

  @override
  State<InterviewPreparationHistoryScreen> createState() =>
      _InterviewPreparationHistoryScreenState();
}

class _InterviewPreparationHistoryScreenState
    extends State<InterviewPreparationHistoryScreen> {
  late final AiApi _api;

  final List<Map<String, dynamic>> _items = [];

  bool _loading = true;
  bool _loadingMore = false;
  bool _opening = false;

  String? _error;

  int _page = 1;
  int _totalPages = 1;
  int _total = 0;

  @override
  void initState() {
    super.initState();

    _api = AiApi(widget.token);

    _load();
  }

  // ========================================
  // 11. LOAD HISTORY
  // ========================================

  Future<void> _load({bool loadMore = false}) async {
    if (_loadingMore || _opening) return;

    if (loadMore && (_loading || _page >= _totalPages)) {
      return;
    }

    final requestedPage = loadMore ? _page + 1 : 1;

    setState(() {
      _error = null;

      if (loadMore) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
    });

    try {
      final response = await _api.getPreparationHistory(
        applicationId: widget.applicationId,
        page: requestedPage,
        limit: 20,
      );

      final items = aiMapList(response['data']);

      final pagination = aiMap(response['pagination']);

      if (!mounted) return;

      setState(() {
        if (!loadMore) {
          _items.clear();
        }

        final ids = _items.map((item) => item['id']).toSet();

        for (final item in items) {
          if (ids.add(item['id'])) {
            _items.add(item);
          }
        }

        _page = requestedPage;

        _totalPages = (pagination['totalPages'] as num?)?.toInt() ?? 1;

        _total = (pagination['total'] as num?)?.toInt() ?? _items.length;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  // ========================================
  // 12. OPEN SAVED QUESTIONS
  // ========================================

  Future<void> _open(Map<String, dynamic> item) async {
    if (_opening || _loading) return;

    setState(() {
      _opening = true;
      _error = null;
    });

    try {
      final response = await _api.getInterviewDetail(aiText(item['id']));

      final data = aiMap(response['data']);

      validatePreparationData(data);

      if (!mounted) return;

      Navigator.of(context).pop(data);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _opening = false;
        });
      }
    }
  }

  // ========================================
  // 13. HISTORY ITEM
  // ========================================

  Widget _buildHistoryItem(Map<String, dynamic> item, int index) {
    return AiCard(
      padding: EdgeInsets.zero,

      child: Material(
        color: Colors.transparent,

        borderRadius: BorderRadius.circular(16),

        child: InkWell(
          borderRadius: BorderRadius.circular(16),

          onTap: _opening ? null : () => _open(item),

          child: Padding(
            padding: const EdgeInsets.all(18),

            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        'Bộ câu hỏi '
                        '${(_total - index).clamp(1, _total > 0 ? _total : 1)}',

                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        aiFormatDate(item['createdAt']),

                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        '${item['questionCount'] ?? 5}'
                        ' câu hỏi',

                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 13,
                        ),
                      ),

                      if (aiText(item['cvName']).isNotEmpty) ...[
                        const SizedBox(height: 6),

                        Text(
                          aiText(item['cvName']),

                          maxLines: 1,

                          overflow: TextOverflow.ellipsis,

                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ========================================
  // 14. BUILD HISTORY SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(
          title: const Text('Lịch sử chuẩn bị'),

          actions: [
            IconButton(
              onPressed: _loading || _loadingMore || _opening
                  ? null
                  : () => _load(),

              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        maxWidth: 1100,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Text(
              widget.jobTitle,

              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '$_total bộ câu hỏi',

              style: const TextStyle(color: AppColors.muted),
            ),

            const SizedBox(height: 20),

            if (_loading)
              const AiLoadingState(title: 'Đang tải lịch sử')
            else ...[
              if (_error != null)
                AiErrorState(message: _error!, onRetry: () => _load()),

              if (_items.isEmpty && _error == null)
                const AiEmptyState(
                  title: 'Chưa có bộ câu hỏi',

                  message: 'Hãy chuẩn bị bộ câu hỏi đầu tiên.',
                ),

              if (_opening) const LinearProgressIndicator(),

              for (var i = 0; i < _items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),

                  child: _buildHistoryItem(_items[i], i),
                ),

              if (_loadingMore)
                const LinearProgressIndicator()
              else if (_page < _totalPages)
                OutlinedButton(
                  onPressed: _opening ? null : () => _load(loadMore: true),

                  child: const Text('Xem thêm'),
                ),
            ],

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
