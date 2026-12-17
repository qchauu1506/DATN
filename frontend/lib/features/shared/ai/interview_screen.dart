import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../../candidate/data/cv_api.dart';
import '../../candidate/data/cv_model.dart';
import '../../candidate/data/job_api.dart';
import '../../candidate/data/job_model.dart';

import 'ai_api.dart';
import 'ai_widgets.dart';
import 'speech_input.dart';

// ==========================================
// 1. CV SOURCE
// ==========================================

enum InterviewCvSource { none, saved, uploaded }

// ==========================================
// 2. INTERVIEW SCREEN
// ==========================================

class InterviewScreen extends StatefulWidget {
  const InterviewScreen({
    super.key,
    required this.token,
    this.jobTitle = '',
    this.jobId,
  });

  final String token;
  final String jobTitle;
  final String? jobId;

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  late final AiApi _api;

  String? _jobId;
  String _jobTitle = '';

  InterviewCvSource _cvSource = InterviewCvSource.none;

  List<CvModel> _cvs = [];
  String? _cvId;
  PlatformFile? _file;

  bool _loadingCvs = false;
  bool _busy = false;

  String? _cvError;
  String? _error;

  Map<String, dynamic>? _session;

  bool get _hasFixedJob => widget.jobId != null && widget.jobId!.isNotEmpty;

  bool get _canStart {
    if (_busy || _jobId == null) {
      return false;
    }

    switch (_cvSource) {
      case InterviewCvSource.none:
        return true;

      case InterviewCvSource.saved:
        return !_loadingCvs && _cvId != null;

      case InterviewCvSource.uploaded:
        return _file != null;
    }
  }

  @override
  void initState() {
    super.initState();

    _api = AiApi(widget.token);

    _jobId = widget.jobId;
    _jobTitle = widget.jobTitle;
  }

  // ========================================
  // 3. SELECT JOB
  // ========================================

  Future<void> _selectJob() async {
    if (_busy || _hasFixedJob) return;

    final job = await Navigator.of(context).push<JobModel>(
      MaterialPageRoute(builder: (_) => const InterviewJobPicker()),
    );

    if (!mounted || job == null) return;

    setState(() {
      _jobId = job.id;
      _jobTitle = job.title;
      _session = null;
      _error = null;
    });
  }

  // ========================================
  // 4. LOAD CVS
  // ========================================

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

        if (!cvs.any((cv) => cv.id == _cvId)) {
          _cvId = cvs.isEmpty ? null : cvs.first.id;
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

  void _changeCvSource(InterviewCvSource source) {
    if (_busy) return;

    setState(() {
      _cvSource = source;
      _session = null;
      _error = null;
    });

    if (source == InterviewCvSource.saved && _cvs.isEmpty) {
      _loadCvs();
    }
  }

  // ========================================
  // 5. PICK CV
  // ========================================

  Future<void> _pickCv() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final file = await AiApi.pickCv();

      if (!mounted || file == null) return;

      setState(() {
        _file = file;
        _session = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ========================================
  // 6. START OR RESUME PRACTICE
  // ========================================

  Future<void> _start({bool forceNew = false}) async {
    if (!_canStart) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    Map<String, dynamic>? session;

    try {
      if (forceNew) {
        final confirmed = await confirmNewAiQuestions(
          context,
          unfinished: _session?['status'] == 'in_progress',
        );

        if (!mounted || !confirmed) return;
      }

      if (!mounted) return;

      final response = await _api.startPractice(
        jobId: _jobId!,

        cvId: _cvSource == InterviewCvSource.saved ? _cvId : null,

        file: _cvSource == InterviewCvSource.uploaded ? _file : null,

        forceNew: forceNew,

        consent: true,
      );

      final data = aiMap(response['data']);

      validatePracticeSession(data);

      if (!mounted) return;

      session = data;

      setState(() {
        _session = data;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }

    if (!mounted || session == null) return;

    await _openSession(session);
  }

  // ========================================
  // 7. OPEN PRACTICE SESSION
  // ========================================

  Future<void> _openSession(Map<String, dynamic> session) async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            InterviewPracticeScreen(token: widget.token, session: session),
      ),
    );

    if (!mounted || updated == null) return;

    setState(() {
      _session = updated;
    });
  }

  // ========================================
  // 8. OPEN HISTORY
  // ========================================

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InterviewPracticeHistoryScreen(
          token: widget.token,

          // Trang chủ: toàn bộ lịch sử.
          // Chi tiết JD: lịch sử của JD đó.
          jobId: _hasFixedJob ? widget.jobId : null,
        ),
      ),
    );
  }

  // ========================================
  // 9. JOB SELECTOR
  // ========================================

  Widget _buildJobSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Vị trí công việc',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600),
        ),

        const SizedBox(height: 10),

        Material(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),

          child: InkWell(
            borderRadius: BorderRadius.circular(14),

            onTap: _busy || _hasFixedJob ? null : _selectJob,

            child: Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),

              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _jobTitle.isEmpty
                          ? 'Chọn công việc muốn luyện tập'
                          : _jobTitle,

                      style: TextStyle(
                        color: _jobTitle.isEmpty
                            ? AppColors.muted
                            : AppColors.navy,

                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  if (!_hasFixedJob)
                    const Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ========================================
  // 10. CV SOURCE SELECTOR
  // ========================================

  Widget _buildCvSource() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Hồ sơ tham chiếu',
          style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600),
        ),

        const SizedBox(height: 8),

        RadioGroup<InterviewCvSource>(
          groupValue: _cvSource,

          onChanged: (value) {
            if (value != null && !_busy) {
              _changeCvSource(value);
            }
          },

          child: Column(
            children: [
              RadioListTile<InterviewCvSource>(
                value: InterviewCvSource.none,
                enabled: !_busy,
                contentPadding: EdgeInsets.zero,

                title: const Text('Không sử dụng CV'),

                subtitle: const Text('Luyện tập dựa trên JD'),
              ),

              RadioListTile<InterviewCvSource>(
                value: InterviewCvSource.saved,
                enabled: !_busy,
                contentPadding: EdgeInsets.zero,

                title: const Text('Sử dụng CV của tôi'),
              ),

              RadioListTile<InterviewCvSource>(
                value: InterviewCvSource.uploaded,
                enabled: !_busy,
                contentPadding: EdgeInsets.zero,

                title: const Text('Tải CV từ thiết bị'),
              ),
            ],
          ),
        ),

        if (_cvSource == InterviewCvSource.saved) _buildSavedCv(),

        if (_cvSource == InterviewCvSource.uploaded) _buildUploadedCv(),
      ],
    );
  }

  Widget _buildSavedCv() {
    if (_loadingCvs) {
      return const LinearProgressIndicator();
    }

    if (_cvError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_cvError!),

          TextButton(
            onPressed: _busy ? null : _loadCvs,
            child: const Text('Tải lại'),
          ),
        ],
      );
    }

    if (_cvs.isEmpty) {
      return const Text(
        'Bạn chưa có CV đã lưu. '
        'Hãy tải CV từ thiết bị hoặc '
        'luyện tập không cần CV.',
      );
    }

    return DropdownButtonFormField<String>(
      key: ValueKey(_cvId),

      initialValue: _cvId,

      isExpanded: true,

      decoration: const InputDecoration(labelText: 'Chọn CV'),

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
                _cvId = value;
                _session = null;
              });
            },
    );
  }

  Widget _buildUploadedCv() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_file != null) ...[
            Text(
              _file!.name,

              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 6),

            Text('${(_file!.size / 1048576).toStringAsFixed(2)} MB'),

            const SizedBox(height: 12),
          ],

          OutlinedButton.icon(
            onPressed: _busy ? null : _pickCv,

            icon: const Icon(Icons.upload_file_outlined, size: 20),

            label: Text(_file == null ? 'Chọn tệp CV' : 'Chọn tệp khác'),
          ),

          const SizedBox(height: 8),

          const Text(
            'PDF hoặc DOCX · Tối đa 5 MB',
            textAlign: TextAlign.center,

            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ========================================
  // 11. SETUP FORM
  // ========================================

  Widget _buildSetupForm() {
    return AiCard(
      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const AiSectionTitle(title: 'Thiết lập buổi luyện tập'),

          const SizedBox(height: 24),

          _buildJobSelector(),

          const SizedBox(height: 24),

          _buildCvSource(),

          const SizedBox(height: 20),

          const Divider(color: AppColors.border),

          const SizedBox(height: 16),

          const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Số câu hỏi'),

                    SizedBox(height: 6),

                    Text(
                      '05 câu',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          FilledButton(
            onPressed: _canStart ? () => _start() : null,

            child: Text(_busy ? 'Đang xử lý...' : 'Bắt đầu luyện tập'),
          ),

          const SizedBox(height: 10),

          OutlinedButton(
            onPressed: _canStart ? () => _start(forceNew: true) : null,

            child: const Text('Tạo bộ câu hỏi mới'),
          ),
        ],
      ),
    );
  }

  // ========================================
  // 12. BUILD SETUP SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: AiPageBody(
        header: AppBar(
          title: const Text('Luyện tập phỏng vấn'),

          actions: [
            TextButton(
              onPressed: _busy ? null : _openHistory,

              child: const Text('Lịch sử'),
            ),

            const SizedBox(width: 8),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            const AiCareerBanner(
              eyebrow: 'SẴN SÀNG CHO CƠ HỘI MỚI',

              title: 'Tự tin trước mỗi cuộc phỏng vấn',

              description:
                  'Luyện tập theo yêu cầu tuyển dụng '
                  'thực tế và từng bước hoàn thiện '
                  'kỹ năng của bạn.',

              imagePath:
                  'assets/images/career/'
                  'interview_banner.jpg',
            ),

            const SizedBox(height: 20),

            _buildSetupForm(),

            if (_busy) ...[
              const SizedBox(height: 16),

              const LinearProgressIndicator(),
            ],

            if (_error != null) ...[
              const SizedBox(height: 16),

              AiErrorState(message: _error!),
            ],

            if (_session != null) ...[
              const SizedBox(height: 16),

              AiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    const Text(
                      'Buổi luyện tập gần nhất',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 12),

                    AiStatusChip(status: aiText(_session!['status'])),

                    const SizedBox(height: 12),

                    OutlinedButton(
                      onPressed: _busy ? null : () => _openSession(_session!),

                      child: Text(
                        _session!['status'] == 'completed'
                            ? 'Xem kết quả'
                            : 'Tiếp tục luyện tập',
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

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

// ==========================================
// 13. VALIDATE SESSION
// ==========================================

void validatePracticeSession(Map<String, dynamic> data) {
  final questions = aiMapList(data['questions']);

  if (aiText(data['id']).isEmpty ||
      questions.length != 5 ||
      data['type'] != 'practice') {
    throw const FormatException('Dữ liệu buổi luyện tập không hợp lệ.');
  }

  for (var i = 0; i < 5; i++) {
    if (questions[i]['questionNo'] != i + 1 ||
        aiText(questions[i]['question']).isEmpty) {
      throw const FormatException('Bộ câu hỏi không hợp lệ.');
    }
  }

  if (!['in_progress', 'evaluating', 'completed'].contains(data['status'])) {
    throw const FormatException('Trạng thái luyện tập không hợp lệ.');
  }
}

// ==========================================
// 14. JOB PICKER
// ==========================================

class InterviewJobPicker extends StatefulWidget {
  const InterviewJobPicker({super.key});

  @override
  State<InterviewJobPicker> createState() => _InterviewJobPickerState();
}

class _InterviewJobPickerState extends State<InterviewJobPicker> {
  final _search = TextEditingController();

  final List<JobModel> _jobs = [];

  bool _loading = true;
  bool _loadingMore = false;

  String? _error;

  String _keyword = '';

  int _page = 1;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _loadJobs();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadJobs({bool loadMore = false}) async {
    if (_loadingMore) return;

    if (loadMore && (_loading || _page >= _totalPages)) {
      return;
    }

    final requestedPage = loadMore ? _page + 1 : 1;

    if (!loadMore) {
      _keyword = _search.text.trim();
    }

    setState(() {
      _error = null;

      if (loadMore) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
    });

    try {
      final result = await JobApi().getJobs(
        page: requestedPage,
        limit: 12,
        keyword: _keyword,
      );

      if (!mounted) return;

      setState(() {
        if (!loadMore) {
          _jobs.clear();
        }

        final ids = _jobs.map((job) => job.id).toSet();

        for (final job in result.jobs) {
          if (ids.add(job.id)) {
            _jobs.add(job);
          }
        }

        _page = requestedPage;
        _totalPages = result.totalPages;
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

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _loadingMore;

    return Scaffold(
      body: AiPageBody(
        header: AppBar(title: const Text('Chọn vị trí luyện tập')),
        maxWidth: 1100,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            const Text(
              'Bạn muốn luyện tập cho '
              'công việc nào?',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 20),

            TextField(
              controller: _search,
              enabled: !busy,
              textInputAction: TextInputAction.search,

              onSubmitted: (_) {
                if (!busy) {
                  _loadJobs();
                }
              },

              decoration: InputDecoration(
                hintText: 'Tìm tên công việc...',

                suffixIcon: IconButton(
                  onPressed: busy ? null : () => _loadJobs(),

                  icon: const Icon(Icons.search_rounded),
                ),
              ),
            ),

            const SizedBox(height: 20),

            if (_loading)
              const AiLoadingState(title: 'Đang tải công việc')
            else ...[
              if (_error != null)
                AiErrorState(message: _error!, onRetry: () => _loadJobs())
              else if (_jobs.isEmpty)
                const AiEmptyState(
                  title: 'Không tìm thấy công việc',

                  message:
                      'Hãy thử tìm kiếm bằng '
                      'từ khóa khác.',
                ),

              for (final job in _jobs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),

                  child: AiCard(
                    padding: EdgeInsets.zero,

                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),

                      title: Text(
                        job.title,

                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),

                        child: Text(
                          '${job.companyName}\n'
                          '${job.location}',
                        ),
                      ),

                      trailing: const Icon(
                        Icons.chevron_right,
                        color: AppColors.muted,
                      ),

                      onTap: () => Navigator.of(context).pop(job),
                    ),
                  ),
                ),

              if (_loadingMore)
                const LinearProgressIndicator()
              else if (_page < _totalPages)
                OutlinedButton(
                  onPressed: () => _loadJobs(loadMore: true),

                  child: const Text('Xem thêm công việc'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 15. PRACTICE SCREEN
// ==========================================

class InterviewPracticeScreen extends StatefulWidget {
  const InterviewPracticeScreen({
    super.key,
    required this.token,
    required this.session,
  });

  final String token;
  final Map<String, dynamic> session;

  @override
  State<InterviewPracticeScreen> createState() =>
      _InterviewPracticeScreenState();
}

class _InterviewPracticeScreenState extends State<InterviewPracticeScreen>
    with WidgetsBindingObserver {
  final _speechInput = InterviewSpeechInput();

  void _speechChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(_speechInput.stop());
    }
  }

  void _startSpeech() {
    if (!_editable || _speechInput.busy) return;
    FocusScope.of(context).unfocus();
    final index = _current;
    final controller = _controllers[index];
    unawaited(
      _speechInput.start(
        initialText: controller.text,
        onText: (text) {
          if (!mounted ||
              !_editable ||
              _current != index ||
              controller.text == text) {
            return;
          }
          controller.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
          _onAnswerChanged(text);
        },
      ),
    );
  }

  late final AiApi _api;

  late Map<String, dynamic> _session;

  late List<Map<String, dynamic>> _questions;

  late List<TextEditingController> _controllers;

  Timer? _saveTimer;

  Future<void>? _saveTask;

  int _revision = 0;
  int _savedRevision = 0;

  int _current = 0;

  bool _saving = false;
  bool _busy = false;
  bool _allowPop = false;

  String? _error;
  String? _saveError;

  String get _id => aiText(_session['id']);

  String get _status => aiText(_session['status']);

  bool get _completed => _status == 'completed';

  bool get _evaluating => _status == 'evaluating';

  bool get _editable => !_busy && _status == 'in_progress';

  int get _answeredCount => _controllers
      .where((controller) => controller.text.trim().isNotEmpty)
      .length;

  bool get _dirty => _revision != _savedRevision;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speechInput.addListener(_speechChanged);

    _api = AiApi(widget.token);

    _session = Map<String, dynamic>.from(widget.session);

    validatePracticeSession(_session);

    _questions = aiMapList(_session['questions']);

    _controllers = _questions.map((question) {
      return TextEditingController(text: aiText(question['answer']));
    }).toList();

    final firstUnanswered = _controllers.indexWhere(
      (controller) => controller.text.trim().isEmpty,
    );

    _current = firstUnanswered < 0 ? 0 : firstUnanswered;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _speechInput.removeListener(_speechChanged);
    _speechInput.dispose();
    _saveTimer?.cancel();

    for (final controller in _controllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ========================================
  // 16. ANSWER PAYLOAD
  // ========================================

  List<Map<String, dynamic>> _answerPayload() {
    return List.generate(
      5,
      (index) => {
        'questionNo': index + 1,

        'answer': _controllers[index].text.trim(),
      },
    );
  }

  // ========================================
  // 17. DEBOUNCED AUTOSAVE
  // ========================================

  void _onAnswerChanged(String value) {
    if (!_editable) return;

    setState(() {
      _revision++;
      _saveError = null;
    });

    _saveTimer?.cancel();

    _saveTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_busy) {
        unawaited(_autosave());
      }
    });
  }

  Future<void> _autosave() async {
    try {
      await _flushDraft();
    } catch (_) {
      // _flushDraft đã hiển thị lỗi.
      // Không tự động gửi lại liên tục.
    }
  }

  Future<void> _flushDraft() async {
    _saveTimer?.cancel();

    if (_status != 'in_progress') {
      return;
    }

    // Chờ request lưu nháp trước đó kết thúc.
    // Không để nhiều PATCH chạy đồng thời.
    while (_saveTask != null) {
      await _saveTask!;
    }

    if (!mounted) return;

    while (_dirty) {
      final revision = _revision;
      final answers = _answerPayload();

      setState(() {
        _saving = true;
        _saveError = null;
      });

      final task = () async {
        final response = await _api.savePracticeAnswers(
          interviewId: _id,
          answers: answers,
        );

        if (!mounted) return;

        final data = aiMap(response['data']);

        validatePracticeSession(data);

        setState(() {
          _session = data;
          _savedRevision = revision;
        });
      }();

      _saveTask = task;

      try {
        await task;
      } catch (error) {
        if (mounted) {
          setState(() {
            _saveError = error.toString();
          });
        }

        rethrow;
      } finally {
        _saveTask = null;

        if (mounted) {
          setState(() {
            _saving = false;
          });
        }
      }

      if (!mounted) return;
    }
  }

  // ========================================
  // 18. CHANGE QUESTION
  // ========================================

  void _goToQuestion(int index) {
    if (_busy || index < 0 || index >= 5) {
      return;
    }

    unawaited(_speechInput.stop());
    FocusScope.of(context).unfocus();

    setState(() {
      _current = index;
    });

    if (_dirty) {
      unawaited(_autosave());
    }
  }

  // ========================================
  // 19. REFRESH SESSION
  // ========================================

  Future<void> _refreshSession() async {
    if (_busy) return;
    unawaited(_speechInput.stop());

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final response = await _api.getInterviewDetail(_id);

      final data = aiMap(response['data']);

      validatePracticeSession(data);

      if (!mounted) return;

      setState(() {
        _session = data;

        _questions = aiMapList(data['questions']);

        for (var i = 0; i < 5; i++) {
          _controllers[i].text = aiText(_questions[i]['answer']);
        }

        _revision = 0;
        _savedRevision = 0;
        _saveError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ========================================
  // 20. CONFIRM SUBMISSION
  // ========================================

  Future<bool> _confirmSubmit() async {
    final unanswered = 5 - _answeredCount;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Nộp bài luyện tập?'),

          content: Text(
            unanswered > 0
                ? 'Bạn còn $unanswered câu chưa '
                      'trả lời. Những câu bỏ trống '
                      'sẽ được tính 0 điểm. '
                      'Bạn có muốn nộp bài không?'
                : 'Hệ thống sẽ đánh giá toàn bộ '
                      '5 câu trả lời. Bạn không thể '
                      'chỉnh sửa bài sau khi hoàn thành.',
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),

              child: const Text('Tiếp tục luyện tập'),
            ),

            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),

              child: const Text('Nộp bài'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  // ========================================
  // 21. SUBMIT PRACTICE
  // ========================================

  Future<void> _submit() async {
    if (_busy || _completed) return;
    unawaited(_speechInput.stop());

    FocusScope.of(context).unfocus();

    _saveTimer?.cancel();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final confirmed = await _confirmSubmit();

      if (!mounted || !confirmed) return;

      if (!mounted) return;

      // Chờ PATCH đang chạy kết thúc.
      // POST submit gửi đủ 5 câu trả lời.
      if (_saveTask != null) {
        try {
          await _saveTask;
        } catch (_) {
          // Submit vẫn gửi toàn bộ câu trả lời.
        }
      }

      if (!mounted) return;

      final response = await _api.submitPractice(
        interviewId: _id,
        answers: _answerPayload(),
        consent: true,
      );

      final data = aiMap(response['data']);

      validatePracticeSession(data);

      if (data['status'] != 'completed') {
        throw const FormatException('Bài luyện tập chưa được chấm xong.');
      }

      if (!mounted) return;

      setState(() {
        _session = data;

        _questions = aiMapList(data['questions']);

        _savedRevision = _revision;
        _saveError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);

        // Nếu hủy nộp bài, tiếp tục lưu nháp.
        if (_editable && _dirty) {
          unawaited(_autosave());
        }
      }
    }
  }

  // ========================================
  // 22. SAVE AND EXIT
  // ========================================

  Future<void> _exit() async {
    if (_busy || _allowPop) return;
    unawaited(_speechInput.stop());

    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
    });

    try {
      if (!_completed && !_evaluating) {
        await _flushDraft();
      }

      if (!mounted) return;

      setState(() {
        _allowPop = true;
      });

      // Chờ PopScope cập nhật trước khi pop.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop(_session);
        }
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _busy = false;
      });

      final leave = await showDialog<bool>(
        context: context,

        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Chưa lưu được câu trả lời'),

            content: const Text(
              'Kết nối máy chủ gặp lỗi. '
              'Nếu thoát bây giờ, những thay đổi '
              'chưa được lưu có thể bị mất.',
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),

                child: const Text('Ở lại'),
              ),

              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),

                child: const Text('Thoát'),
              ),
            ],
          );
        },
      );

      if (!mounted || leave != true) return;

      setState(() {
        _allowPop = true;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop(_session);
        }
      });
    }
  }

  // ========================================
  // 23. SAVE STATUS
  // ========================================

  Widget _buildSaveStatus() {
    final String message;
    final Color color;

    if (_saveError != null) {
      message = 'Chưa lưu được thay đổi';
      color = Colors.redAccent;
    } else if (_saving) {
      message = 'Đang lưu...';
      color = AppColors.muted;
    } else if (_dirty) {
      message = 'Có thay đổi chưa lưu';
      color = AppColors.muted;
    } else {
      message = 'Đã lưu bản nháp';
      color = AppColors.green;
    }

    return Text(message, style: TextStyle(color: color, fontSize: 12));
  }

  // ========================================
  // 24. PROGRESS
  // ========================================

  Widget _buildProgress() {
    return AiCard(
      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            aiText(_session['jobTitle']),

            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              const Text('Tiến độ trả lời'),

              const Spacer(),

              Text(
                '$_answeredCount/5 câu',

                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          LinearProgressIndicator(
            value: _answeredCount / 5,

            minHeight: 6,

            borderRadius: BorderRadius.circular(8),

            backgroundColor: AppColors.lightBlue,

            color: AppColors.blue,
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i == 4 ? 0 : 8),

                    child: _questionTab(i),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          _buildSaveStatus(),
        ],
      ),
    );
  }

  Widget _questionTab(int index) {
    final selected = _current == index;

    final answered = _controllers[index].text.trim().isNotEmpty;

    final background = selected
        ? AppColors.blue
        : answered
        ? AppColors.green.withValues(alpha: 0.10)
        : AppColors.background;

    final foreground = selected
        ? Colors.white
        : answered
        ? AppColors.green
        : AppColors.muted;

    return Material(
      color: background,

      borderRadius: BorderRadius.circular(12),

      child: InkWell(
        borderRadius: BorderRadius.circular(12),

        onTap: _busy ? null : () => _goToQuestion(index),

        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),

          child: Text(
            '${index + 1}'.padLeft(2, '0'),

            textAlign: TextAlign.center,

            style: TextStyle(color: foreground, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  // ========================================
  // 25. QUESTION CONTENT
  // ========================================

  Widget _buildQuestion() {
    final question = _questions[_current];

    return AiCard(
      padding: const EdgeInsets.all(20),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            'CÂU HỎI ${_current + 1} / 5',

            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 11,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 14),

          Text(
            aiText(question['question']),

            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 21,
              height: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 20),

          const Divider(color: AppColors.border),

          const SizedBox(height: 20),

          const Text(
            'Câu trả lời của bạn',

            style: TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            key: ValueKey(_current),

            controller: _controllers[_current],

            enabled: _editable,
            readOnly: _speechInput.busy,

            minLines: 7,
            maxLines: 14,
            maxLength: 4000,

            keyboardType: TextInputType.multiline,

            textInputAction: TextInputAction.newline,

            onChanged: _onAnswerChanged,

            decoration: const InputDecoration(
              hintText: 'Nhập câu trả lời hoặc sử dụng microphone...',

              alignLabelWithHint: true,
            ),
          ),

          const SizedBox(height: 12),
          SpeechInput(
            input: _speechInput,
            enabled: _editable,
            onStart: _startSpeech,
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _current == 0 || _busy
                      ? null
                      : () => _goToQuestion(_current - 1),

                  child: const Text('Câu trước'),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: FilledButton(
                  onPressed: _current == 4 || _busy
                      ? null
                      : () => _goToQuestion(_current + 1),

                  child: const Text('Câu tiếp theo'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================================
  // 26. EVALUATING STATE
  // ========================================

  Widget _buildEvaluating() {
    return AiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const AiSectionTitle(
            title: 'Bài đang được đánh giá',

            subtitle:
                'Hãy kiểm tra trạng thái trước '
                'khi gửi lại yêu cầu.',
          ),

          const SizedBox(height: 20),

          FilledButton(
            onPressed: _busy ? null : _refreshSession,

            child: const Text('Kiểm tra kết quả'),
          ),

          const SizedBox(height: 10),

          OutlinedButton(
            onPressed: _busy ? null : _submit,

            child: const Text('Thử chấm điểm lại'),
          ),

          const SizedBox(height: 10),

          const Text(
            'Nếu lần chấm trước bị gián đoạn, '
            'Backend cho phép thử lại sau khi '
            'khóa xử lý hết hạn.',
          ),
        ],
      ),
    );
  }

  // ========================================
  // 27. BUILD PRACTICE SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    return PopScope<Map<String, dynamic>>(
      canPop: _allowPop,

      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          unawaited(_exit());
        }
      },

      child: Scaffold(
        backgroundColor: AppColors.background,

        body: AiPageBody(
          header: AppBar(
            title: Text(_completed ? 'Kết quả luyện tập' : 'Buổi luyện tập'),

            leading: IconButton(
              onPressed: _busy ? null : _exit,

              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              if (_completed)
                InterviewResultContent(data: _session)
              else if (_evaluating)
                _buildEvaluating()
              else ...[
                _buildProgress(),

                const SizedBox(height: 16),

                _buildQuestion(),

                const SizedBox(height: 16),

                if (_saveError != null)
                  AiErrorState(
                    message: _saveError!,
                    onRetry: _busy ? null : _autosave,
                  ),

                const SizedBox(height: 12),

                FilledButton(
                  onPressed: _busy ? null : _submit,

                  child: Text(_busy ? 'Đang xử lý...' : 'Nộp bài luyện tập'),
                ),
              ],

              if (_busy) ...[
                const SizedBox(height: 16),

                const LinearProgressIndicator(),
              ],

              if (_error != null) ...[
                const SizedBox(height: 16),

                AiErrorState(message: _error!),

                const SizedBox(height: 8),

                if (!_dirty || _evaluating)
                  TextButton(
                    onPressed: _busy ? null : _refreshSession,

                    child: const Text('Kiểm tra trạng thái bài'),
                  ),
              ],

              const SizedBox(height: 12),

              OutlinedButton(
                onPressed: _busy ? null : _exit,

                child: Text(
                  _completed ? 'Quay về trang luyện tập' : 'Lưu và thoát',
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 28. INTERVIEW RESULT CONTENT
// ==========================================

class InterviewResultContent extends StatelessWidget {
  const InterviewResultContent({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final score = data['overallScore'];
    final cvName = aiText(data['cvName']).trim();

    final questions = aiMapList(data['questions']);

    if (score is! num || !score.isFinite || score < 0 || score > 100) {
      return const AiErrorState(message: 'Điểm tổng chưa hợp lệ.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        AiScoreSummary(
          score: score,

          title: aiText(data['jobTitle']),

          subtitle: cvName.isEmpty
              ? 'Hoàn thành 5 câu hỏi'
              : 'CV tham chiếu: $cvName\nHoàn thành 5 câu hỏi',
        ),

        const SizedBox(height: 16),

        AiCard(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const AiSectionTitle(title: 'Nhận xét tổng thể'),

              const SizedBox(height: 14),

              Text(
                aiText(
                  data['overallFeedback'],
                  fallback: 'Chưa có nhận xét tổng thể.',
                ),

                style: const TextStyle(color: AppColors.navy, height: 1.7),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        const Text(
          'Đánh giá từng câu hỏi',

          style: TextStyle(
            color: AppColors.navy,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 16),

        for (final question in questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),

            child: _QuestionResultCard(question: question),
          ),

        const SizedBox(height: 8),

        Text(
          'Hoàn thành: '
          '${aiFormatDate(data['completedAt'])}',

          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),

        const SizedBox(height: 12),

        const Text(
          aiDisclaimer,

          style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }
}

// ==========================================
// 29. QUESTION RESULT CARD
// ==========================================

class _QuestionResultCard extends StatelessWidget {
  const _QuestionResultCard({required this.question});

  final Map<String, dynamic> question;

  Widget _section(String title, Widget content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          Text(
            title,

            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 8),

          content,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final evaluation = aiMap(question['evaluation']);

    final score = evaluation['score'];

    final scoreText = score is num
        ? '${aiFormatScore(score)}/100'
        : 'Chưa có điểm';

    return AiExpandableSection(
      title:
          'Câu ${question['questionNo']}'
          ' · $scoreText',

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          _section(
            'Nội dung câu hỏi',

            Text(
              aiText(question['question']),

              style: const TextStyle(color: AppColors.navy, height: 1.6),
            ),
          ),

          _section(
            'Câu trả lời của bạn',

            Container(
              padding: const EdgeInsets.all(14),

              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),

              child: Text(
                aiText(
                  question['answer'],
                  fallback: 'Bạn chưa trả lời câu hỏi này.',
                ),

                style: const TextStyle(color: AppColors.navy, height: 1.6),
              ),
            ),
          ),

          _section(
            'Nhận xét',

            Text(
              aiText(evaluation['feedback']),

              style: const TextStyle(color: AppColors.navy, height: 1.6),
            ),
          ),

          _section(
            'Điểm mạnh',

            AiBulletList(
              items: aiStringList(evaluation['strengths']),

              color: AppColors.green,

              emptyMessage: 'Chưa ghi nhận điểm mạnh rõ ràng.',
            ),
          ),

          _section(
            'Điểm cần cải thiện',

            AiBulletList(
              items: aiStringList(evaluation['improvements']),

              color: AppColors.muted,
            ),
          ),

          _section(
            'Gợi ý câu trả lời',

            Container(
              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: AppColors.lightBlue,

                borderRadius: BorderRadius.circular(12),
              ),

              child: Text(
                aiText(
                  evaluation['suggestedAnswer'],
                  fallback: 'Chưa có câu trả lời gợi ý.',
                ),

                style: const TextStyle(color: AppColors.navy, height: 1.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 30. PRACTICE HISTORY SCREEN
// ==========================================

class InterviewPracticeHistoryScreen extends StatefulWidget {
  const InterviewPracticeHistoryScreen({
    super.key,
    required this.token,
    this.jobId,
  });

  final String token;
  final String? jobId;

  @override
  State<InterviewPracticeHistoryScreen> createState() =>
      _InterviewPracticeHistoryScreenState();
}

class _InterviewPracticeHistoryScreenState
    extends State<InterviewPracticeHistoryScreen> {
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

  Future<void> _load({bool loadMore = false}) async {
    if (_loadingMore) return;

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
      final response = await _api.getPracticeHistory(
        jobId: widget.jobId,
        page: requestedPage,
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

  Future<void> _open(Map<String, dynamic> item) async {
    if (_opening) return;

    setState(() {
      _opening = true;
      _error = null;
    });

    try {
      final response = await _api.getInterviewDetail(aiText(item['id']));

      final data = aiMap(response['data']);

      validatePracticeSession(data);

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              InterviewPracticeScreen(token: widget.token, session: data),
        ),
      );

      if (mounted) {
        await _load();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  Widget _historyItem(Map<String, dynamic> item) {
    final score = item['overallScore'];

    final status = aiText(item['status']);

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
                        aiText(item['jobTitle']),

                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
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

                      AiStatusChip(status: status),

                      if (status != 'completed') ...[
                        const SizedBox(height: 8),

                        Text(
                          '${item['answeredCount'] ?? 0}'
                          '/5 câu đã trả lời',
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                if (score is num && status == 'completed')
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

                      const Text('/ 100'),
                    ],
                  ),

                const SizedBox(width: 8),

                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AiPageBody(
        header: AppBar(
          title: const Text('Lịch sử luyện tập'),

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
            const Text(
              'Hành trình luyện tập',

              style: TextStyle(
                color: AppColors.navy,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 8),

            Text('$_total buổi luyện tập'),

            const SizedBox(height: 20),

            if (_loading)
              const AiLoadingState(title: 'Đang tải lịch sử')
            else ...[
              if (_error != null)
                AiErrorState(message: _error!, onRetry: () => _load()),

              if (_items.isEmpty && _error == null)
                const AiEmptyState(
                  title: 'Chưa có buổi luyện tập',

                  message: 'Hãy chọn công việc và bắt đầu luyện tập.',
                ),

              if (_opening) const LinearProgressIndicator(),

              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),

                  child: _historyItem(item),
                ),

              if (_loadingMore)
                const LinearProgressIndicator()
              else if (_page < _totalPages)
                OutlinedButton(
                  onPressed: _opening ? null : () => _load(loadMore: true),

                  child: const Text('Xem thêm'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
