import 'package:flutter/material.dart';

import 'user_report_api.dart';

/// Dùng lại ở Chi tiết tin, Chi tiết công ty, Chi tiết ứng viên.
/// role='candidate' => targetType job/company; role='recruiter' => candidate.
class ReportViolationButton extends StatelessWidget {
  final String accessToken;
  final String role;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String? applicationId;
  final String label;

  const ReportViolationButton({
    super.key,
    required this.accessToken,
    required this.role,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    this.applicationId,
    this.label = 'Báo cáo vi phạm',
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.flag_outlined, size: 19),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFB65368),
        side: const BorderSide(color: Color(0xFFEAB7C0)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      ),
      onPressed: () async {
        final sent = await showDialog<bool>(
          context: context,
          builder: (_) => _ViolationReportDialog(
            accessToken: accessToken,
            role: role,
            targetType: targetType,
            targetId: targetId,
            targetTitle: targetTitle,
            applicationId: applicationId,
          ),
        );
        if (sent == true && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Đã tiếp nhận báo cáo. Bạn có thể theo dõi ở “Báo cáo của tôi”.'),
          ));
        }
      },
    );
  }
}

class _ViolationReportDialog extends StatefulWidget {
  final String accessToken;
  final String role;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String? applicationId;

  const _ViolationReportDialog({
    required this.accessToken,
    required this.role,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.applicationId,
  });

  @override
  State<_ViolationReportDialog> createState() => _ViolationReportDialogState();
}

class _ViolationReportDialogState extends State<_ViolationReportDialog> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  String _reason = 'misleading';
  String? _error;
  bool _sending = false;

  static const reasons = <String, String>{
    'misleading': 'Thông tin sai lệch',
    'fraud': 'Có dấu hiệu lừa đảo hoặc giả mạo',
    'spam': 'Spam hoặc tin rác',
    'inappropriate': 'Nội dung hoặc hành vi không phù hợp',
    'other': 'Lý do khác',
  };

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    setState(() { _sending = true; _error = null; });
    try {
      await UserReportApi(
        accessToken: widget.accessToken,
        role: widget.role,
      ).submit(
        targetType: widget.targetType,
        targetId: widget.targetId,
        applicationId: widget.applicationId,
        reason: _reason,
        description: _description.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(children: [
        Icon(Icons.flag_outlined, color: Color(0xFFB65368)),
        SizedBox(width: 10),
        Expanded(child: Text('Gửi báo cáo vi phạm')),
      ]),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đối tượng: ${widget.targetTitle}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _reason,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Lý do báo cáo'),
                  items: reasons.entries.map((item) => DropdownMenuItem<String>(
                    value: item.key,
                    child: Text(item.value, overflow: TextOverflow.ellipsis),
                  )).toList(),
                  onChanged: _sending ? null : (value) {
                    if (value != null) setState(() => _reason = value);
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _description,
                  enabled: !_sending,
                  maxLength: 1000,
                  minLines: 4,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả sự việc',
                    alignLabelWithHint: true,
                    hintText: 'Mô tả sự việc cụ thể để Admin có cơ sở xác minh...',
                  ),
                  validator: (value) {
                    final length = (value ?? '').trim().length;
                    if (length < 12) return 'Nhập ít nhất 12 ký tự mô tả.';
                    if (length > 1000) return 'Nội dung tối đa 1000 ký tự.';
                    return null;
                  },
                ),
                const Text('Báo cáo không đồng nghĩa với việc khóa hoặc gỡ ngay. '
                    'Admin sẽ xác minh trước khi quyết định.',
                  style: TextStyle(color: Color(0xFF75839C), fontSize: 12)),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Color(0xFFB65368))),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        FilledButton.icon(
          onPressed: _sending ? null : _submit,
          icon: _sending
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.send_outlined),
          label: const Text('Gửi báo cáo'),
        ),
      ],
    );
  }
}
