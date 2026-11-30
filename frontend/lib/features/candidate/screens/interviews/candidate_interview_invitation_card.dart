import 'package:flutter/material.dart';

import '../../../recruiter/data/interview_template_api.dart';

/// Gắn trực tiếp bên dưới thông tin lịch đã có; không thay màn hình Candidate.
class CandidateInterviewInvitationCard extends StatefulWidget {
  final String accessToken;
  final String applicationId;

  const CandidateInterviewInvitationCard({
    super.key,
    required this.accessToken,
    required this.applicationId,
  });

  @override
  State<CandidateInterviewInvitationCard> createState() =>
      _CandidateInterviewInvitationCardState();
}

class _CandidateInterviewInvitationCardState
    extends State<CandidateInterviewInvitationCard> {
  late Future<InterviewLetterInvitation?> _future;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CandidateInterviewInvitationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.applicationId != widget.applicationId ||
        oldWidget.accessToken != widget.accessToken) {
      _expanded = false;
    }
    // Candidate nhấn làm mới ở màn hình cha thì đọc lại thư,
    // kể cả khi applicationId và thời gian lịch không đổi.
    _load();
  }

  void _load() {
    _future = InterviewTemplateApi(widget.accessToken)
        .getInvitation(widget.applicationId);
  }

  void _refresh() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<InterviewLetterInvitation?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Không tải được thư mời · Thử lại'),
            ),
          );
        }
        final letter = snapshot.data;
        // Không hiển thị thư cũ của phiên bản lịch trước.
        if (letter == null || !letter.isCurrent) {
          return const SizedBox.shrink();
        }
        return Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F6FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE0ECFF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Row(
                  children: [
                    const Icon(Icons.mark_email_read_outlined,
                        color: Color(0xFF4588DC)),
                    const SizedBox(width: 9),
                    const Expanded(child: Text(
                      'Thư mời từ nhà tuyển dụng',
                      style: TextStyle(
                        color: Color(0xFF203653),
                        fontWeight: FontWeight.w800,
                      ),
                    )),
                    Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  ],
                ),
              ),
              if (_expanded) ...[
                const Divider(height: 23),
                SelectableText(letter.subject, style: const TextStyle(
                  color: Color(0xFF203653),
                  fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 12),
                SelectableText(letter.body, style: const TextStyle(
                  color: Color(0xFF344967),
                  height: 1.65,
                )),
                const SizedBox(height: 10),
                const Text('Bạn có thể xác nhận hoặc xin đổi lịch ở phần phản hồi bên dưới.',
                  style: TextStyle(color: Color(0xFF718096), fontSize: 12)),
              ],
            ],
          ),
        );
      },
    );
  }
}
