import 'package:frontend/features/recruiter/widgets/recruiter_page_banner.dart';
import 'package:frontend/core/config/salio_assets.dart';
import 'package:flutter/material.dart';

import '../../data/recruiter_applicant_api.dart';
import '../../data/recruiter_interview_api.dart';
import '../../data/recruiter_interview_feedback_api.dart';
import '../../data/interview_template_api.dart';
import 'interview_templates_screen.dart';
import '../shared/recruiter_candidate_avatar.dart';

class RecruiterInterviewsPanel extends StatefulWidget {
  final String accessToken;

  const RecruiterInterviewsPanel({super.key, required this.accessToken});

  @override
  State<RecruiterInterviewsPanel> createState() =>
      _RecruiterInterviewsPanelState();
}

class _RecruiterInterviewsPanelState extends State<RecruiterInterviewsPanel> {
  static const _blue = Color(0xFF4588DC);
  static const _navy = Color(0xFF203653);
  static const _muted = Color(0xFF718096);
  static const _border = Color(0xFFE1EAF4);

  late final RecruiterInterviewApi _api;
  late final RecruiterApplicantApi _applicantApi;
  late final RecruiterInterviewFeedbackApi _feedbackApi;

  List<SalioInterview> _interviews = [];
  Map<String, RecruiterInterviewFeedback> _feedbackByApplication = {};
  String? _feedbackError;

  String _filter = 'all';
  String? _error;
  String? _busyId;

  bool _loading = true;
  bool _openingCreate = false;

  @override
  void initState() {
    super.initState();

    _api = RecruiterInterviewApi(widget.accessToken);

    _applicantApi = RecruiterApplicantApi(widget.accessToken);

    _feedbackApi = RecruiterInterviewFeedbackApi(widget.accessToken);

    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await _api.getRecruiterInterviews();

      // Lịch vẫn hiển thị bình thường nếu API phản hồi tạm lỗi.
      Map<String, RecruiterInterviewFeedback> feedbacks = {};
      String? feedbackError;
      try {
        feedbacks = await _feedbackApi.getFeedbacks();
      } catch (error) {
        feedbackError = error.toString();
      }

      items.sort((a, b) {
        final aActive = a.interview?.status == 'scheduled';
        final bActive = b.interview?.status == 'scheduled';

        if (aActive != bActive) {
          return aActive ? -1 : 1;
        }

        final aDate =
            a.interview?.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        final bDate =
            b.interview?.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);

        return aActive ? aDate.compareTo(bDate) : bDate.compareTo(aDate);
      });

      if (!mounted) return;

      setState(() {
        _interviews = items;
        _feedbackByApplication = feedbacks;
        _feedbackError = feedbackError;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error
            ? const Color(0xFFB85266)
            : const Color(0xFF278B71),
      ),
    );
  }

  Future<List<RecruiterApplication>> _getShortlistedApplications() async {
    final result = <RecruiterApplication>[];

    // Backend phân trang, tối đa 100 đơn mỗi lần.
    // Tải đủ các trang thay vì chỉ hiển thị
    // 20 ứng viên đầu tiên.
    var page = 1;

    while (true) {
      final response = await _applicantApi.getApplications(
        page: page,
        limit: 100,
        status: 'shortlisted',
      );

      result.addAll(response.applications);

      if (page >= response.totalPages || response.applications.isEmpty) {
        break;
      }

      page++;
    }

    return result;
  }

  // Đợi dialog đóng hoàn toàn rồi mới cập nhật danh sách ngoài dialog.
  // Tránh tháo cây InheritedWidget/Overlay khi hiệu ứng đóng còn chạy.
  Future<bool?> _showInterviewEditor({
    required List<RecruiterApplication> candidates,
    SalioInterview? existing,
    DateTime? suggestedAt,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<bool>(
      context: context,
      barrierDismissible: false,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (_) => _InterviewEditorDialog(
        api: _api,
        accessToken: widget.accessToken,
        candidates: candidates,
        existing: existing,
        suggestedAt: suggestedAt,
      ),
    );

    final result = await navigator.push<bool>(route);
    await route.completed;
    return result;
  }

  Future<void> _createInterview() async {
    if (_openingCreate) return;

    setState(() => _openingCreate = true);

    try {
      final candidates = await _getShortlistedApplications();

      if (!mounted) return;

      if (candidates.isEmpty) {
        _message(
          'Chưa có ứng viên qua sơ tuyển. '
          'Hãy vào tab Ứng viên và chuyển '
          'một hồ sơ sang "Qua sơ tuyển".',
          error: true,
        );
        return;
      }

      final saved = await _showInterviewEditor(candidates: candidates);

      if (saved == true && mounted) {
        _message('Đã tạo lịch phỏng vấn.');
        await _load();
      }
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _openingCreate = false);
      }
    }
  }

  Future<void> _openTemplates() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            InterviewTemplatesScreen(accessToken: widget.accessToken),
      ),
    );
  }

  Future<void> _editInterview(
    SalioInterview entry, {
    DateTime? suggestedAt,
  }) async {
    final saved = await _showInterviewEditor(
      candidates: const [],
      existing: entry,
      suggestedAt: suggestedAt,
    );

    if (saved == true && mounted) {
      _message('Đã cập nhật lịch phỏng vấn.');
      await _load();
    }
  }

  Future<bool> _confirm(String title, String content) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Không'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Xác nhận'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _cancelInterview(SalioInterview entry) async {
    final confirmed = await _confirm(
      'Hủy lịch phỏng vấn',
      'Bạn có chắc muốn hủy lịch '
          'của ${entry.candidateName.isEmpty ? "ứng viên" : entry.candidateName}? '
          'Đơn sẽ được chuyển về trạng thái qua sơ tuyển.',
    );

    if (!confirmed || !mounted) return;

    setState(() => _busyId = entry.applicationId);

    try {
      await _api.cancel(entry.applicationId);
      _message('Đã hủy lịch phỏng vấn.');
      await _load();
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  Future<void> _completeInterview(SalioInterview entry, String decision) async {
    final decisionLabel = decision == 'hired' ? 'Đã tuyển' : 'Không phù hợp';

    final confirmed = await _confirm(
      'Hoàn tất phỏng vấn',
      'Xác nhận kết quả "$decisionLabel" '
          'cho ${entry.candidateName.isEmpty ? "ứng viên" : entry.candidateName}? '
          'Thao tác này sẽ kết thúc quá trình '
          'xét tuyển của đơn ứng tuyển.',
    );

    if (!confirmed || !mounted) return;

    setState(() => _busyId = entry.applicationId);

    try {
      await _api.complete(
        applicationId: entry.applicationId,
        decision: decision,
      );

      _message('Đã lưu kết quả phỏng vấn.');
      await _load();
    } catch (error) {
      _message(error.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'scheduled':
        return _blue;
      case 'completed':
        return const Color(0xFF278B71);
      case 'cancelled':
        return const Color(0xFFBE6570);
      default:
        return _muted;
    }
  }

  // Hiển thị phản hồi thuộc ĐÚNG phiên bản lịch hiện tại.
  // Việc chọn giờ đề xuất chỉ mở form đổi lịch có sẵn;
  // lịch chỉ đổi khi Recruiter nhấn "Lưu thay đổi".
  Widget _feedbackSection(SalioInterview entry) {
    if (_feedbackError != null) {
      return const SizedBox.shrink();
    }

    final feedback = _feedbackByApplication[entry.applicationId];
    if (feedback == null) return const SizedBox.shrink();

    Color color;
    IconData icon;
    switch (feedback.status) {
      case 'confirmed':
        color = const Color(0xFF298D73);
        icon = Icons.check_circle_outline;
        break;
      case 'reschedule_requested':
        color = const Color(0xFFB47A2F);
        icon = Icons.event_repeat_outlined;
        break;
      default:
        color = _blue;
        icon = Icons.schedule_outlined;
    }

    final requested = feedback.status == 'reschedule_requested';
    final busy = _busyId != null;

    String formatTime(DateTime date) {
      final local = date.toLocal();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${two(local.hour)}:${two(local.minute)} · '
          '${two(local.day)}/${two(local.month)}/${local.year}';
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  feedback.statusLabel,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (requested) ...[
            const SizedBox(height: 11),
            const Text(
              'Lý do xin đổi lịch',
              style: TextStyle(color: _navy, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text(
              feedback.reason.isEmpty
                  ? 'Ứng viên chưa ghi lý do.'
                  : feedback.reason,
              style: const TextStyle(color: _navy, height: 1.5),
            ),
            const SizedBox(height: 12),
            const Text(
              'Thời gian ứng viên đề xuất',
              style: TextStyle(color: _navy, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            for (final time in feedback.proposedTimes)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: _blue,
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formatTime(time),
                        style: const TextStyle(color: _navy),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: busy || !time.isAfter(DateTime.now())
                          ? null
                          : () => _editInterview(entry, suggestedAt: time),
                      child: const Text('Chọn giờ này'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 5),
            TextButton.icon(
              onPressed: busy ? null : () => _editInterview(entry),
              icon: const Icon(Icons.edit_calendar_outlined, size: 17),
              label: const Text('Đề xuất thời gian khác'),
            ),
            const SizedBox(height: 4),
            const Text(
              'Lịch hiện tại chỉ thay đổi sau khi bạn lưu lịch mới. '
              'Ứng viên sẽ cần xác nhận lại.',
              style: TextStyle(color: _muted, fontSize: 12, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }

  Widget _header() => RecruiterPageBanner(
    title: 'Lịch phỏng vấn',
    subtitle: 'Chủ động kết nối ứng viên, sắp xếp cuộc hẹn và quản lý kết quả tuyển dụng.',
    imagePath: SalioAssets.recruiterInterviews,
    actions: [
      FilledButton.icon(onPressed: _openingCreate ? null : _createInterview, icon: const Icon(Icons.add_rounded), label: Text(_openingCreate ? 'Đang tải ứng viên...' : 'Đặt lịch phỏng vấn'), style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _navy, minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), tapTargetSize: MaterialTapTargetSize.padded, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
      OutlinedButton.icon(onPressed: _openTemplates, icon: const Icon(Icons.description_outlined), label: const Text('Mẫu thư mời'), style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70), minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), tapTargetSize: MaterialTapTargetSize.padded, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    ],
  );

  Widget _summary(int scheduled, int completed, int cancelled) => LayoutBuilder(builder: (context, box) {
    final items = [
      ('Đã lên lịch', scheduled, _blue, Icons.event_available_outlined),
      ('Hoàn tất', completed, const Color(0xFF278B71), Icons.task_alt_outlined),
      ('Đã hủy', cancelled, const Color(0xFFBE6570), Icons.event_busy_outlined),
      ('Yêu cầu đổi lịch', _feedbackByApplication.values.where((item) => item.status == 'reschedule_requested').length, const Color(0xFFB47A2F), Icons.event_repeat_outlined),
    ];
    final columns = box.maxWidth >= 760 ? 4 : box.maxWidth >= 330 ? 2 : 1;
    final width = (box.maxWidth - 12 * (columns - 1)) / columns;
    return Wrap(spacing: 12, runSpacing: 12, children: [for (var i = 0; i < items.length; i++) Container(width: width, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _border), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(items[i].$4, color: items[i].$3, size: 27), const SizedBox(height: 12),
      Text(_loading || _error != null || (i == 3 && _feedbackError != null) ? '—' : '${items[i].$2}', style: TextStyle(color: items[i].$3, fontSize: 28, fontWeight: FontWeight.w800)),
      Text(items[i].$1, style: const TextStyle(color: _muted, fontSize: 12)),
    ]))]);
  });

  Widget _labelChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _interviewCard(SalioInterview entry) {
    final interview = entry.interview;
    if (interview == null) {
      return const SizedBox.shrink();
    }

    final active = interview.status == 'scheduled';
    final canComplete =
        active &&
        interview.scheduledAt != null &&
        !interview.scheduledAt!.isAfter(DateTime.now());

    final busy = _busyId != null;
    final color = _statusColor(interview.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RecruiterCandidateAvatar(
                key: ValueKey('interview-avatar-${entry.applicationId}'),
                accessToken: widget.accessToken,
                applicationId: entry.applicationId,
                radius: 25,
              ),

              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.candidateName.isEmpty
                          ? 'Ứng viên'
                          : entry.candidateName,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.jobTitle,
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                    if (entry.candidateEmail.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          entry.candidateEmail,
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _labelChip(interview.statusLabel, color),
              _labelChip(interview.modeLabel, const Color(0xFF8266B9)),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(color: _border),
          const SizedBox(height: 12),

          _info(Icons.calendar_month_outlined, interview.timeLabel),
          _info(Icons.timer_outlined, '${interview.durationMinutes} phút'),
          if (interview.mode == 'online')
            _info(Icons.videocam_outlined, interview.meetingUrl)
          else
            _info(Icons.location_on_outlined, interview.address),

          if (interview.note.isNotEmpty)
            _info(Icons.notes_outlined, interview.note),

          if (interview.status == 'completed')
            _info(
              Icons.task_alt_outlined,
              'Kết quả: ${interview.decisionLabel}',
            ),

          if (active) _feedbackSection(entry),

          if (active) ...[
            const SizedBox(height: 15),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _editInterview(entry),
                  icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                  label: const Text('Đổi lịch'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _cancelInterview(entry),
                  icon: const Icon(Icons.event_busy_outlined, size: 18),
                  label: const Text('Hủy lịch'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    visualDensity: VisualDensity.standard,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                if (canComplete) ...[
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => _completeInterview(entry, 'hired'),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Đã tuyển'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      visualDensity: VisualDensity.standard,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => _completeInterview(entry, 'rejected'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Không phù hợp'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      visualDensity: VisualDensity.standard,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ],
            ),

            if (!canComplete)
              const Padding(
                padding: EdgeInsets.only(top: 9),
                child: Text(
                  'Có thể ghi nhận kết quả '
                  'sau thời điểm phỏng vấn.',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _info(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _blue, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: SelectableText(
              value.isEmpty ? 'Chưa cung cấp' : value,
              style: const TextStyle(color: _navy, height: 1.5, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _interviews.where((entry) {
      if (_filter == 'all') return true;
      if (_filter == 'reschedule_requested' ||
          _filter == 'confirmed' ||
          _filter == 'pending') {
        return _feedbackByApplication[entry.applicationId]?.status == _filter;
      }
      return entry.interview?.status == _filter;
    }).toList();

    final scheduled = _interviews
        .where((entry) => entry.interview?.status == 'scheduled')
        .length;

    final completed = _interviews
        .where((entry) => entry.interview?.status == 'completed')
        .length;

    final cancelled = _interviews
        .where((entry) => entry.interview?.status == 'cancelled')
        .length;

    return RecruiterPageLayout(
      banner: _header(),
      gap: 19,
      children: [

        _summary(scheduled, completed, cancelled),
        const SizedBox(height: 14),
        if (_feedbackError != null) Text('Chưa tải được phản hồi ứng viên: $_feedbackError', style: const TextStyle(color: Color(0xFFB85266), fontSize: 12)),
        Row(children: [const Expanded(child: Text('Danh sách lịch phỏng vấn', style: TextStyle(color: _navy, fontSize: 19, fontWeight: FontWeight.w800))), IconButton(tooltip: 'Làm mới', onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded, color: _blue))]),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.only(left: 3, bottom: 8),
          child: Text(
            'Lọc lịch phỏng vấn',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF344967),
            ),
          ),
        ),
        DropdownButtonFormField<String>(
          key: ValueKey(_filter),
          initialValue: _filter,
          isExpanded: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.filter_alt_outlined),
          ),
          items: const [
            DropdownMenuItem(value: 'all', child: Text('Tất cả lịch')),
            DropdownMenuItem(value: 'scheduled', child: Text('Đã lên lịch')),
            DropdownMenuItem(value: 'completed', child: Text('Đã hoàn tất')),
            DropdownMenuItem(value: 'cancelled', child: Text('Đã hủy')),
            DropdownMenuItem(
              value: 'pending',
              child: Text('Chờ ứng viên xác nhận'),
            ),
            DropdownMenuItem(
              value: 'confirmed',
              child: Text('Ứng viên đã xác nhận'),
            ),
            DropdownMenuItem(
              value: 'reschedule_requested',
              child: Text('Yêu cầu đổi lịch'),
            ),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() => _filter = value);
            }
          },
        ),

        const SizedBox(height: 21),

        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(35),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_error != null)
          Column(
            children: [
              Text(_error!, style: const TextStyle(color: Color(0xFFBE6570))),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
            ],
          )
        else if (visible.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: const Column(
              children: [
                Icon(Icons.event_note_outlined, size: 45, color: _blue),
                SizedBox(height: 12),
                Text(
                  'Chưa có lịch phỏng vấn phù hợp.',
                  style: TextStyle(color: _muted),
                ),
              ],
            ),
          )
        else
          ...visible.map(_interviewCard),
      ],
    );
  }
}

// ======================================
// FORM ĐẶT / ĐỔI LỊCH
// ======================================

class _InterviewEditorDialog extends StatefulWidget {
  final RecruiterInterviewApi api;
  final String accessToken;
  final List<RecruiterApplication> candidates;
  final SalioInterview? existing;
  final DateTime? suggestedAt;

  const _InterviewEditorDialog({
    required this.api,
    required this.accessToken,
    required this.candidates,
    this.existing,
    this.suggestedAt,
  });

  @override
  State<_InterviewEditorDialog> createState() => _InterviewEditorDialogState();
}

class _InterviewEditorDialogState extends State<_InterviewEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  final _meetingUrl = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();

  late final InterviewTemplateApi _templateApi;
  List<InterviewLetterTemplate> _templates = [];
  String? _selectedTemplateId;
  bool _loadingTemplates = true;
  String? _templateError;

  // Nếu lịch đã lưu nhưng ghi thư bị lỗi, chỉ gửi lại thư.
  bool _scheduleSaved = false;
  InterviewLetterPreview? _pendingPreview;
  String? _pendingTemplateId;

  String? _applicationId;
  String _mode = 'online';

  int _duration = 60;

  late DateTime _scheduledAt;

  String? _error;
  bool _saving = false;

  static const _blue = Color(0xFF4588DC);
  static const _muted = Color(0xFF718096);

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _templateApi = InterviewTemplateApi(widget.accessToken);
    _loadTemplates();

    final interview = widget.existing?.interview;

    final tomorrow = DateTime.now().add(const Duration(days: 1));

    _scheduledAt =
        widget.suggestedAt?.toLocal() ??
        interview?.scheduledAt?.toLocal() ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);

    _applicationId = widget.existing?.applicationId;

    if (interview != null) {
      _mode = interview.mode;
      _duration = interview.durationMinutes;
      _meetingUrl.text = interview.meetingUrl;
      _address.text = interview.address;
      _note.text = interview.note;
    }
  }

  @override
  void dispose() {
    _meetingUrl.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    try {
      final items = await _templateApi.getTemplates();
      if (!mounted) return;
      setState(() {
        _templates = items;
        if (!items.any((t) => t.id == _selectedTemplateId)) {
          final defaults = items.where((t) => t.isDefault);
          _selectedTemplateId = defaults.isNotEmpty
              ? defaults.first.id
              : (items.isNotEmpty ? items.first.id : null);
        }
        _templateError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _templateError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingTemplates = false);
    }
  }

  Future<InterviewLetterPreview?> _confirmLetterPreview(
    InterviewLetterPreview preview,
  ) async {
    final subject = TextEditingController(text: preview.subject);
    final body = TextEditingController(text: preview.body);
    final formKey = GlobalKey<FormState>();
    // DialogRoute.completed chỉ hoàn thành sau khi hiệu ứng đóng
    // và các OverlayEntry của form xem trước đã được gỡ bỏ.
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<InterviewLetterPreview>(
      context: context,
      barrierDismissible: false,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xem trước thư mời phỏng vấn'),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tiêu đề thư',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 7),
                  TextFormField(
                    controller: subject,
                    maxLength: 200,
                    validator: (s) => (s ?? '').trim().isEmpty
                        ? 'Không được để trống.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Nội dung gửi cho ứng viên',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 7),
                  TextFormField(
                    controller: body,
                    maxLength: 6000,
                    minLines: 9,
                    maxLines: 14,
                    validator: (s) => (s ?? '').trim().isEmpty
                        ? 'Không được để trống.'
                        : null,
                  ),
                  const Text(
                    'Bạn có thể chỉnh riêng nội dung thư này. '
                    'Mẫu gốc của công ty sẽ không thay đổi.',
                    style: TextStyle(color: Color(0xFF718096), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Quay lại'),
          ),
          FilledButton.icon(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(
                dialogContext,
                InterviewLetterPreview(
                  subject: subject.text.trim(),
                  body: body.text.trim(),
                ),
              );
            },
            icon: const Icon(Icons.send_outlined),
            label: const Text('Đặt lịch & gửi trong Salio'),
          ),
        ],
      ),
    );

    try {
      final result = await navigator.push<InterviewLetterPreview>(route);
      // Không dispose controller khi dialog còn trong reverse animation.
      await route.completed;
      return result;
    } finally {
      subject.dispose();
      body.dispose();
    }
  }

  String get _dateText {
    String pad(int number) => number.toString().padLeft(2, '0');

    return '${pad(_scheduledAt.hour)}:'
        '${pad(_scheduledAt.minute)}'
        ' · ${pad(_scheduledAt.day)}/'
        '${pad(_scheduledAt.month)}/'
        '${_scheduledAt.year}';
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    final initial = _scheduledAt.isBefore(today) ? today : _scheduledAt;

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Chọn ngày phỏng vấn',
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
      helpText: 'Chọn giờ phỏng vấn',
    );

    if (time == null || !mounted) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    // Không setState trên form trong lúc Navigator đang pop route này.
    var closingDialog = false;

    if (_applicationId == null || _applicationId!.isEmpty) {
      setState(() => _error = 'Vui lòng chọn một ứng viên.');
      return;
    }
    if (!_scheduleSaved && !_scheduledAt.isAfter(DateTime.now())) {
      setState(() => _error = 'Ngày giờ phỏng vấn phải ở tương lai.');
      return;
    }
    if (_loadingTemplates || _templateError != null || _templates.isEmpty) {
      setState(
        () => _error =
            'Chưa có mẫu thư mời. Hãy đóng form và tạo mẫu trong "Mẫu thư mời phỏng vấn", rồi đặt lịch.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      // Chỉ xem trước lần đầu; lần gửi lại nếu lỗi không tạo lịch trùng.
      if (!_scheduleSaved) {
        final selectedId = _selectedTemplateId!;
        final preview = await _templateApi.preview(
          applicationId: _applicationId!,
          templateId: selectedId,
          scheduledAt: _scheduledAt,
          durationMinutes: _duration,
          mode: _mode,
          meetingUrl: _meetingUrl.text,
          address: _address.text,
          note: _note.text,
        );
        if (!mounted) return;
        final accepted = await _confirmLetterPreview(preview);
        if (!mounted || accepted == null) return;

        _pendingTemplateId = selectedId;
        _pendingPreview = accepted;

        // Dùng lại API cũ đã kiểm thử thành công của Salio.
        if (_editing) {
          await widget.api.reschedule(
            applicationId: _applicationId!,
            scheduledAt: _scheduledAt,
            durationMinutes: _duration,
            mode: _mode,
            meetingUrl: _meetingUrl.text,
            address: _address.text,
            note: _note.text,
          );
        } else {
          await widget.api.schedule(
            applicationId: _applicationId!,
            scheduledAt: _scheduledAt,
            durationMinutes: _duration,
            mode: _mode,
            meetingUrl: _meetingUrl.text,
            address: _address.text,
            note: _note.text,
          );
        }
        _scheduleSaved = true;
      }

      await _templateApi.sendInvitation(
        applicationId: _applicationId!,
        templateId: _pendingTemplateId!,
        subjectOverride: _pendingPreview!.subject,
        bodyOverride: _pendingPreview!.body,
      );

      if (!mounted) return;
      closingDialog = true;
      Navigator.of(context, rootNavigator: true).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = _scheduleSaved
              ? 'Lịch đã lưu thành công nhưng thư mời chưa gửi được: $error '
                    'Bấm lại "Gửi lại thư" để thử lại, không tạo thêm lịch.'
              : 'Chưa thể đặt/đổi lịch: $error';
        });
      }
    } finally {
      if (mounted && !closingDialog) {
        setState(() => _saving = false);
      }
    }
  }

  String? _validateUrl(String? value) {
    if (_mode != 'online') return null;

    final uri = Uri.tryParse((value ?? '').trim());

    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'Nhập liên kết HTTPS hợp lệ.';
    }

    return null;
  }

  String? _validateAddress(String? value) {
    if (_mode != 'onsite') return null;

    final text = (value ?? '').trim();

    if (text.length < 5 || text.length > 300) {
      return 'Địa chỉ cần từ 5 đến 300 ký tự.';
    }

    return null;
  }

  // Đưa tiêu đề ra ngoài ô nhập để không chồng lên viền.
  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 3, bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF344967),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_editing ? 'Thay đổi lịch phỏng vấn' : 'Đặt lịch phỏng vấn'),
      content: SizedBox(
        width: 530,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_editing) ...[
                  _fieldLabel('Ứng viên qua sơ tuyển'),
                  DropdownButtonFormField<String>(
                    initialValue: _applicationId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      hintText: 'Chọn ứng viên',
                      prefixIcon: Icon(Icons.person_search_outlined),
                    ),
                    items: widget.candidates
                        .map(
                          (app) => DropdownMenuItem(
                            value: app.id,
                            child: Text(
                              '${app.candidateName} '
                              '· ${app.jobTitle}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _applicationId = value);
                    },
                    validator: (value) =>
                        value == null ? 'Chọn ứng viên.' : null,
                  ),
                  const SizedBox(height: 18),
                ] else ...[
                  Text(
                    widget.existing!.candidateName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.existing!.jobTitle,
                    style: const TextStyle(color: _muted),
                  ),
                  const SizedBox(height: 18),
                ],

                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDateTime,
                  icon: const Icon(Icons.calendar_month_rounded),
                  label: Text('Ngày giờ: $_dateText'),
                ),

                const SizedBox(height: 20),

                _fieldLabel('Thời lượng phỏng vấn'),
                DropdownButtonFormField<int>(
                  initialValue: _duration,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.timer_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 15, child: Text('15 phút')),
                    DropdownMenuItem(value: 30, child: Text('30 phút')),
                    DropdownMenuItem(value: 45, child: Text('45 phút')),
                    DropdownMenuItem(value: 60, child: Text('60 phút')),
                    DropdownMenuItem(value: 90, child: Text('90 phút')),
                    DropdownMenuItem(value: 120, child: Text('120 phút')),
                    DropdownMenuItem(value: 180, child: Text('180 phút')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _duration = value);
                    }
                  },
                ),

                const SizedBox(height: 18),

                _fieldLabel('Hình thức phỏng vấn'),
                DropdownButtonFormField<String>(
                  initialValue: _mode,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.video_call_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'online',
                      child: Text('Trực tuyến'),
                    ),
                    DropdownMenuItem(value: 'onsite', child: Text('Trực tiếp')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _mode = value);
                    }
                  },
                ),

                const SizedBox(height: 18),

                if (_mode == 'online') ...[
                  _fieldLabel('Link phòng họp'),
                  TextFormField(
                    controller: _meetingUrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      hintText: 'https://meet.google.com/...',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                    validator: _validateUrl,
                  ),
                ] else ...[
                  _fieldLabel('Địa chỉ phỏng vấn'),
                  TextFormField(
                    controller: _address,
                    maxLength: 300,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Số nhà, đường, thành phố...',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: _validateAddress,
                  ),
                ],

                const SizedBox(height: 18),

                _fieldLabel('Ghi chú cho ứng viên'),
                TextFormField(
                  controller: _note,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    hintText:
                        'Người phụ trách, những gì '
                        'cần chuẩn bị...',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                ),

                const SizedBox(height: 18),
                _fieldLabel('Mẫu thư mời phỏng vấn'),
                if (_loadingTemplates)
                  const LinearProgressIndicator()
                else if (_templateError != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _templateError!,
                        style: const TextStyle(color: Color(0xFFC05B69)),
                      ),
                      TextButton(
                        onPressed: _loadTemplates,
                        child: const Text('Thử tải lại mẫu'),
                      ),
                    ],
                  )
                else if (_templates.isEmpty)
                  const Text(
                    'Công ty chưa có mẫu thư. Đóng form để tạo mẫu trước.',
                    style: TextStyle(color: Color(0xFFC05B69)),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey(_selectedTemplateId),
                    initialValue: _selectedTemplateId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                    items: _templates
                        .map(
                          (template) => DropdownMenuItem(
                            value: template.id,
                            child: Text(
                              '${template.name}${template.isDefault ? " (mặc định)" : ""}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _scheduleSaved
                        ? null
                        : (value) =>
                              setState(() => _selectedTemplateId = value),
                  ),
                const SizedBox(height: 7),
                const Text(
                  'Trước khi đặt lịch, bạn sẽ xem trước và có thể chỉnh nội dung '
                  'thư gửi cho ứng viên. Không có email tự động.',
                  style: TextStyle(
                    color: Color(0xFF718096),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFC05B69),
                      fontSize: 13,
                    ),
                  ),
                ],

                if (_saving) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(color: _blue),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Đóng'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(
            _saving
                ? 'Đang lưu...'
                : _scheduleSaved
                ? 'Gửi lại thư'
                : _editing
                ? 'Lưu lịch & gửi thư'
                : 'Đặt lịch & gửi thư',
          ),
        ),
      ],
    );
  }
}
