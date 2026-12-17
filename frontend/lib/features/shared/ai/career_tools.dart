import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../candidate/data/cv_api.dart';
import '../../candidate/data/cv_model.dart';

import 'ai_api.dart';
import 'ai_widgets.dart';

// =======================================
// 2. CV SOURCE
// =======================================

enum MatchingCvSource { saved, uploaded }

// =======================================
// 3. MATCHING SCREEN
// =======================================

class MatchingScreen extends StatefulWidget {
  const MatchingScreen({
    super.key,
    required this.token,
    required this.jobTitle,
    this.jobId,
    this.applicationId,
  });

  final String token;
  final String jobTitle;

  final String? jobId;
  final String? applicationId;

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> {
  late final AiApi _api;

  MatchingCvSource _source = MatchingCvSource.saved;

  List<CvModel> _cvs = [];

  String? _selectedCvId;

  PlatformFile? _uploadedFile;

  bool _loadingCvs = false;
  bool _pickingFile = false;
  bool _analyzing = false;
  bool _confirming = false;

  String? _cvError;
  String? _analysisError;

  Map<String, dynamic>? _result;

  bool _cached = false;

  bool get _isRecruiter => widget.applicationId != null;

  bool get _busy => _analyzing || _pickingFile || _confirming;

  bool get _validContext => _isRecruiter
      ? widget.applicationId!.trim().isNotEmpty
      : widget.jobId != null && widget.jobId!.trim().isNotEmpty;

  bool get _canAnalyze {
    if (_busy || !_validContext) {
      return false;
    }

    if (_isRecruiter) {
      return true;
    }

    if (_source == MatchingCvSource.saved) {
      return !_loadingCvs && _selectedCvId != null;
    }

    return _uploadedFile != null;
  }

  // =====================================
  // 4. INITIALIZATION
  // =====================================

  @override
  void initState() {
    super.initState();

    _api = AiApi(widget.token);

    if (!_isRecruiter) {
      _loadCvs();
    }
  }

  // =====================================
  // 5. LOAD SAVED CVS
  // =====================================

  Future<void> _loadCvs() async {
    if (_loadingCvs) return;

    setState(() {
      _loadingCvs = true;
      _cvError = null;
    });

    try {
      final cvs = await CvApi().getCvs(widget.token);

      if (!mounted) return;

      setState(() {
        _cvs = cvs;

        final hasSelected = cvs.any((cv) => cv.id == _selectedCvId);

        if (!hasSelected) {
          _selectedCvId = cvs.isEmpty ? null : cvs.first.id;
        }
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _cvError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loadingCvs = false;
        });
      }
    }
  }

  // =====================================
  // 6. CHANGE CV SOURCE
  // =====================================

  void _changeSource(MatchingCvSource source) {
    if (_busy || source == _source) {
      return;
    }

    setState(() {
      _source = source;
      _result = null;
      _analysisError = null;
      _cached = false;
    });
  }

  // =====================================
  // 7. PICK PDF OR DOCX
  // =====================================

  Future<void> _pickFile() async {
    if (_busy) return;

    setState(() {
      _pickingFile = true;
      _analysisError = null;
    });

    try {
      final file = await AiApi.pickCv();

      if (!mounted || file == null) {
        return;
      }

      setState(() {
        _uploadedFile = file;
        _result = null;
        _cached = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _analysisError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _pickingFile = false;
        });
      }
    }
  }

  // =====================================
  // 8. ANALYZE MATCHING
  // =====================================

  Future<void> _analyze() async {
    if (!_canAnalyze) return;

    setState(() {
      _confirming = true;
      _analysisError = null;
    });

    try {
      if (!mounted) return;

      setState(() {
        _confirming = false;
        _analyzing = true;
        _result = null;
        _cached = false;
      });

      final Map<String, dynamic> response;

      if (_isRecruiter) {
        response = await _api.analyzeRecruiterMatching(
          applicationId: widget.applicationId!,
          consent: true,
        );
      } else {
        response = await _api.analyzeCandidateMatching(
          jobId: widget.jobId!,

          cvId: _source == MatchingCvSource.saved ? _selectedCvId : null,

          file: _source == MatchingCvSource.uploaded ? _uploadedFile : null,

          consent: true,
        );
      }

      final data = aiMap(response['data']);

      final result = aiMap(data['result']);

      final score = result['score'];

      if (score is! num || !score.isFinite || score < 0 || score > 100) {
        throw const FormatException('Kết quả đánh giá không hợp lệ.');
      }

      if (!mounted) return;

      setState(() {
        _result = data;
        _cached = response['cached'] == true;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _analysisError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _confirming = false;
          _analyzing = false;
        });
      }
    }
  }

  // =====================================
  // 9. OPEN HISTORY
  // =====================================

  Future<void> _openHistory() async {
    if (!_validContext) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchingHistoryScreen(
          token: widget.token,
          jobTitle: widget.jobTitle,
          jobId: widget.jobId,
          applicationId: widget.applicationId,
        ),
      ),
    );
  }

  // =====================================
  // 10. BANNER
  // =====================================

  Widget _buildBanner() {
    return AiCareerBanner(
      eyebrow: _isRecruiter ? 'QUẢN LÝ TUYỂN DỤNG' : 'PHÁT TRIỂN NGHỀ NGHIỆP',

      title: _isRecruiter
          ? 'Đánh giá hồ sơ ứng tuyển'
          : 'Hiểu rõ thế mạnh của bạn',

      description: _isRecruiter
          ? 'Đối chiếu kinh nghiệm và năng lực '
                'ứng viên với yêu cầu tuyển dụng.'
          : 'Khám phá mức độ phù hợp với công việc '
                'và những kỹ năng cần hoàn thiện.',

      imagePath: 'assets/images/career/matching_banner.jpg',
    );
  }

  // =====================================
  // 11. JOB INFORMATION
  // =====================================

  Widget _buildJobInformation() {
    return AiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isRecruiter ? 'Vị trí tuyển dụng' : 'Vị trí đang quan tâm',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),

          const SizedBox(height: 8),

          Text(
            widget.jobTitle,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // 12. CV SOURCE TABS
  // =====================================

  Widget _buildSourceTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _sourceTab(
              label: 'CV của tôi',
              source: MatchingCvSource.saved,
            ),
          ),

          const SizedBox(width: 4),

          Expanded(
            child: _sourceTab(
              label: 'Tải CV lên',
              source: MatchingCvSource.uploaded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceTab({required String label, required MatchingCvSource source}) {
    final selected = _source == source;

    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),

        onTap: _busy ? null : () => _changeSource(source),

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),

          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),

            border: Border.all(
              color: selected ? AppColors.border : Colors.transparent,
            ),
          ),

          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? AppColors.blueDark : AppColors.muted,

              fontSize: 13,

              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // 13. SAVED CV SELECTOR
  // =====================================

  Widget _buildSavedCvSelector() {
    if (_loadingCvs) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: LinearProgressIndicator(color: AppColors.blue),
      );
    }

    if (_cvError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AiErrorState(message: _cvError!),

          TextButton(
            onPressed: _busy ? null : _loadCvs,
            child: const Text('Tải lại danh sách CV'),
          ),
        ],
      );
    }

    if (_cvs.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Bạn chưa có CV trong tài khoản.'),

          const SizedBox(height: 8),

          TextButton(
            onPressed: _busy
                ? null
                : () => _changeSource(MatchingCvSource.uploaded),

            child: const Text('Tải CV từ thiết bị'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(_selectedCvId),

          initialValue: _selectedCvId,

          isExpanded: true,

          decoration: const InputDecoration(labelText: 'Hồ sơ của bạn'),

          items: _cvs.map((cv) {
            return DropdownMenuItem<String>(
              value: cv.id,
              child: Text(cv.title, overflow: TextOverflow.ellipsis),
            );
          }).toList(),

          onChanged: _busy
              ? null
              : (value) {
                  setState(() {
                    _selectedCvId = value;
                    _result = null;
                    _cached = false;
                    _analysisError = null;
                  });
                },
        ),

        const SizedBox(height: 10),

        const Text(
          'Sử dụng CV đã lưu trong tài khoản.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }

  // =====================================
  // 14. UPLOAD CV SELECTOR
  // =====================================

  Widget _buildUploadedCvSelector() {
    final file = _uploadedFile;

    if (file == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),

            child: InkWell(
              borderRadius: BorderRadius.circular(14),

              onTap: _busy ? null : _pickFile,

              child: Container(
                padding: const EdgeInsets.all(24),

                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),

                  border: Border.all(color: AppColors.border),
                ),

                child: Column(
                  children: [
                    const Icon(
                      Icons.file_upload_outlined,
                      color: AppColors.blue,
                      size: 28,
                    ),

                    const SizedBox(height: 12),

                    Text(
                      _pickingFile ? 'Đang chọn tệp...' : 'Chọn tệp CV',

                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'PDF hoặc DOCX · Tối đa 5 MB',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'File chỉ được dùng để phân tích, '
            'không tự động thêm vào kho CV.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
          ),
        ],
      );
    }

    final sizeMb = file.size / (1024 * 1024);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.description_outlined,
                color: AppColors.blue,
                size: 28,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      '${sizeMb.toStringAsFixed(2)} MB',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Bỏ chọn CV',
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          _uploadedFile = null;
                          _result = null;
                          _cached = false;
                          _analysisError = null;
                        });
                      },
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),

          TextButton(
            onPressed: _busy ? null : _pickFile,
            child: const Text('Chọn tệp khác'),
          ),
        ],
      ),
    );
  }

  // =====================================
  // 15. ANALYSIS FORM
  // =====================================

  Widget _buildAnalysisForm() {
    return AiCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AiSectionTitle(
            title: _isRecruiter ? 'Hồ sơ đánh giá' : 'Chọn hồ sơ đánh giá',
          ),

          const SizedBox(height: 18),

          if (_isRecruiter)
            const Text(
              'Hệ thống sử dụng CV tại thời điểm '
              'ứng viên nộp hồ sơ và yêu cầu '
              'tuyển dụng hiện tại.',
              style: TextStyle(color: AppColors.muted, height: 1.6),
            )
          else ...[
            _buildSourceTabs(),

            const SizedBox(height: 18),

            if (_source == MatchingCvSource.saved)
              _buildSavedCvSelector()
            else
              _buildUploadedCvSelector(),
          ],

          const SizedBox(height: 24),

          FilledButton(
            onPressed: _canAnalyze ? _analyze : null,

            child: Text(
              _analyzing ? 'Đang phân tích...' : 'Phân tích mức độ phù hợp',
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // 16. BUILD MAIN SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(
          title: Text(_isRecruiter ? 'Đánh giá ứng viên' : 'Đánh giá hồ sơ'),

          actions: [
            TextButton(
              onPressed: _validContext ? _openHistory : null,

              child: const Text(
                'Lịch sử',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),

            const SizedBox(width: 8),
          ],
        ),
        maxWidth: 1100,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildBanner(),

            const SizedBox(height: 20),

            _buildJobInformation(),

            const SizedBox(height: 16),

            if (!_validContext)
              const AiErrorState(
                message:
                    'Không tìm thấy thông tin '
                    'vị trí tuyển dụng.',
              )
            else
              _buildAnalysisForm(),

            if (_analyzing) ...[
              const SizedBox(height: 20),

              const AiLoadingState(
                title: 'Đang đánh giá hồ sơ',
                message:
                    'Hệ thống đang đối chiếu '
                    'kinh nghiệm và kỹ năng '
                    'với yêu cầu công việc.',
              ),
            ],

            if (_analysisError != null) ...[
              const SizedBox(height: 16),

              AiErrorState(message: _analysisError!),
            ],

            if (_result != null) ...[
              const SizedBox(height: 24),

              const Text(
                'Kết quả đánh giá',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 16),

              MatchingResultContent(
                data: _result!,
                recruiter: _isRecruiter,
                cached: _cached,
              ),
            ],

            const SizedBox(height: 20),

            const Text(
              aiDisclaimer,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// =======================================
// 17. MATCHING RESULT CONTENT
// Dùng chung cho kết quả mới và lịch sử.
// =======================================

class MatchingResultContent extends StatelessWidget {
  const MatchingResultContent({
    super.key,
    required this.data,
    required this.recruiter,
    this.cached = false,
  });

  final Map<String, dynamic> data;
  final bool recruiter;
  final bool cached;

  @override
  Widget build(BuildContext context) {
    final result = aiMap(data['result']);

    final rawScore = result['score'];

    if (rawScore is! num ||
        !rawScore.isFinite ||
        rawScore < 0 ||
        rawScore > 100) {
      return const AiErrorState(message: 'Dữ liệu kết quả không hợp lệ.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AiScoreSummary(
          score: rawScore,

          title: aiText(data['jobTitle'], fallback: 'Kết quả đánh giá'),

          subtitle: aiText(data['cvName'], fallback: 'Hồ sơ ứng viên'),

          matching: true,
          cached: cached,
        ),

        const SizedBox(height: 12),

        AiOpenSection(
          title: 'Tiêu chí phù hợp',

          child: AiBulletList(
            items: aiStringList(result['matchedCriteria']),

            color: AppColors.green,

            emptyMessage:
                'Chưa ghi nhận tiêu chí '
                'phù hợp rõ ràng.',
          ),
        ),

        const SizedBox(height: 12),

        AiOpenSection(
          title: 'Phân tích kinh nghiệm',

          child: Text(
            aiText(
              result['experienceAnalysis'],

              fallback: 'Chưa có thông tin đánh giá.',
            ),

            style: const TextStyle(
              color: AppColors.navy,
              height: 1.7,
              fontSize: 14,
            ),
          ),
        ),

        const SizedBox(height: 12),

        AiOpenSection(
          title: 'Điểm mạnh',

          child: AiBulletList(
            items: aiStringList(result['strengths']),

            color: AppColors.green,
          ),
        ),

        const SizedBox(height: 12),

        AiOpenSection(
          title: 'Kỹ năng còn thiếu',

          child: AiBulletList(
            items: aiStringList(result['missingSkills']),

            color: AppColors.muted,

            emptyMessage:
                'Chưa ghi nhận kỹ năng '
                'cần bổ sung.',
          ),
        ),

        if (!recruiter) ...[
          const SizedBox(height: 12),

          AiOpenSection(
            title: 'Đề xuất cải thiện CV',

            child: AiBulletList(items: aiStringList(result['recommendations'])),
          ),
        ],

        const SizedBox(height: 16),

        Text(
          'Thời gian đánh giá: '
          '${aiFormatDate(data['createdAt'])}',

          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

// =======================================
// 18. MATCHING HISTORY SCREEN
// =======================================

class MatchingHistoryScreen extends StatefulWidget {
  const MatchingHistoryScreen({
    super.key,
    required this.token,
    required this.jobTitle,
    this.jobId,
    this.applicationId,
  });

  final String token;
  final String jobTitle;

  final String? jobId;
  final String? applicationId;

  @override
  State<MatchingHistoryScreen> createState() => _MatchingHistoryScreenState();
}

class _MatchingHistoryScreenState extends State<MatchingHistoryScreen> {
  late final AiApi _api;

  final List<Map<String, dynamic>> _items = [];

  bool _loading = true;
  bool _loadingMore = false;

  String? _error;

  int _page = 1;
  int _totalPages = 1;
  int _total = 0;

  bool get _isRecruiter => widget.applicationId != null;

  bool get _hasMore => _page < _totalPages;

  @override
  void initState() {
    super.initState();

    _api = AiApi(widget.token);

    _loadHistory();
  }

  // =====================================
  // 19. LOAD HISTORY
  // =====================================

  Future<void> _loadHistory({bool loadMore = false}) async {
    if (_loadingMore) return;

    if (loadMore && (_loading || !_hasMore)) {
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
      final Map<String, dynamic> response;

      if (_isRecruiter) {
        response = await _api.getRecruiterMatchingHistory(
          applicationId: widget.applicationId!,

          page: requestedPage,
        );
      } else {
        response = await _api.getCandidateMatchingHistory(
          jobId: widget.jobId!,

          page: requestedPage,
        );
      }

      final items = aiMapList(response['data']);

      final pagination = aiMap(response['pagination']);

      if (!mounted) return;

      setState(() {
        if (!loadMore) {
          _items.clear();
        }

        final existingIds = _items.map((item) => item['id']).toSet();

        for (final item in items) {
          if (existingIds.add(item['id'])) {
            _items.add(item);
          }
        }

        _page = requestedPage;

        _totalPages = (pagination['totalPages'] as num?)?.toInt() ?? 1;

        _total = (pagination['total'] as num?)?.toInt() ?? _items.length;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  // =====================================
  // 20. OPEN SAVED MATCHING DETAIL
  // =====================================

  void _openDetail(Map<String, dynamic> item) {
    final id = aiText(item['id']);

    if (id.isEmpty) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchingDetailScreen(
          token: widget.token,
          matchingId: id,
          recruiter: _isRecruiter,
        ),
      ),
    );
  }

  // =====================================
  // 21. HISTORY ITEM
  // =====================================

  Widget _buildHistoryItem(Map<String, dynamic> item) {
    final score = item['score'];

    final hasScore =
        score is num && score.isFinite && score >= 0 && score <= 100;

    return AiCard(
      padding: EdgeInsets.zero,

      child: Material(
        color: Colors.transparent,

        borderRadius: BorderRadius.circular(16),

        child: InkWell(
          borderRadius: BorderRadius.circular(16),

          onTap: () => _openDetail(item),

          child: Padding(
            padding: const EdgeInsets.all(18),

            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,

              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        aiText(item['cvName'], fallback: 'Hồ sơ CV'),

                        maxLines: 2,

                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 15,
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

                      const SizedBox(height: 6),

                      Text(
                        item['cvSource'] == 'uploaded'
                            ? 'CV tải trực tiếp'
                            : item['cvSource'] == 'application'
                            ? 'CV ứng tuyển'
                            : 'CV đã lưu',

                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                if (hasScore)
                  Column(
                    children: [
                      Text(
                        aiFormatScore(score),

                        style: TextStyle(
                          color: aiScoreColor(score),
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const Text(
                        '/ 100',

                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ],
                  ),

                const SizedBox(width: 10),

                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // 22. BUILD HISTORY SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(
          title: const Text('Lịch sử đánh giá'),

          actions: [
            IconButton(
              tooltip: 'Làm mới',

              onPressed: _loading || _loadingMore ? null : () => _loadHistory(),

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
              _loading ? 'Đang tải lịch sử...' : '$_total kết quả đánh giá',

              style: const TextStyle(color: AppColors.muted),
            ),

            const SizedBox(height: 24),

            if (_loading)
              const AiLoadingState(title: 'Đang tải lịch sử')
            else if (_error != null && _items.isEmpty)
              AiErrorState(message: _error!, onRetry: () => _loadHistory())
            else if (_items.isEmpty)
              const AiEmptyState(
                title: 'Chưa có kết quả đánh giá',

                message: 'Hãy chọn CV và đánh giá độ phù hợp để bắt đầu.',
              )
            else ...[
              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),

                  child: _buildHistoryItem(item),
                ),

              if (_error != null) AiErrorState(message: _error!),

              if (_loadingMore)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                )
              else if (_hasMore)
                OutlinedButton(
                  onPressed: () => _loadHistory(loadMore: true),

                  child: const Text('Xem thêm'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// =======================================
// 23. MATCHING DETAIL SCREEN
// =======================================

class MatchingDetailScreen extends StatefulWidget {
  const MatchingDetailScreen({
    super.key,
    required this.token,
    required this.matchingId,
    required this.recruiter,
  });

  final String token;
  final String matchingId;
  final bool recruiter;

  @override
  State<MatchingDetailScreen> createState() => _MatchingDetailScreenState();
}

class _MatchingDetailScreenState extends State<MatchingDetailScreen> {
  bool _loading = true;

  String? _error;

  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();

    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await AiApi(
        widget.token,
      ).getMatchingDetail(widget.matchingId);

      if (!mounted) return;

      setState(() {
        _data = aiMap(response['data']);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(title: const Text('Chi tiết đánh giá')),
        maxWidth: 1100,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            if (_loading)
              const AiLoadingState(title: 'Đang tải kết quả')
            else if (_error != null)
              AiErrorState(message: _error!, onRetry: _loadDetail)
            else if (_data != null)
              MatchingResultContent(
                data: _data!,
                recruiter: widget.recruiter,
                cached: true,
              ),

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
          ],
        ),
      ),
    );
  }
}
