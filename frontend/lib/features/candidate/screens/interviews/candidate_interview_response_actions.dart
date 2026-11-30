import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/app_theme.dart';

/// Widget gắn trong từng thẻ của CandidateInterviewsScreen.
/// Giữ nguyên API /api/interview-feedback/:applicationId.
class CandidateInterviewResponseActions extends StatefulWidget {
  final String accessToken;
  final String applicationId;

  const CandidateInterviewResponseActions({
    super.key,
    required this.accessToken,
    required this.applicationId,
  });

  @override
  State<CandidateInterviewResponseActions> createState() =>
      _CandidateInterviewResponseActionsState();
}

class _ChangeRequest {
  final String reason;
  final List<DateTime> times;

  const _ChangeRequest(this.reason, this.times);
}

class _CandidateInterviewResponseActionsState
    extends State<CandidateInterviewResponseActions> {
  static const _navy = Color(0xFF243B5A);
  static const _muted = Color(0xFF718096);
  static const _errorColor = Color(0xFFB75C67);

  bool _loading = true;
  bool _saving = false;
  String _status = 'pending';
  String _reason = '';
  List<DateTime> _proposedTimes = [];
  String? _error;

  String get _path =>
      '/api/interview-feedback/${Uri.encodeComponent(widget.applicationId)}';

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${widget.accessToken}',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(
    covariant CandidateInterviewResponseActions oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.applicationId != widget.applicationId ||
        oldWidget.accessToken != widget.accessToken) {
      _load();
    }
  }

  Future<Map<String, dynamic>> _request(
    String method, {
    Map<String, dynamic>? body,
  }) async {
    late http.Response response;
    try {
      if (method == 'GET') {
        response = await http.get(
          ApiConfig.uri(_path),
          headers: _headers,
        ).timeout(const Duration(seconds: 25));
      } else {
        response = await http.post(
          ApiConfig.uri(_path),
          headers: _headers,
          body: jsonEncode(body ?? {}),
        ).timeout(const Duration(seconds: 25));
      }
    } on TimeoutException {
      throw Exception('Yêu cầu quá thời gian.');
    } on http.ClientException {
      throw Exception('Không kết nối được Backend.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw Exception('Backend trả về dữ liệu không hợp lệ.');
    }
    if (decoded is! Map) {
      throw Exception('Phản hồi API không hợp lệ.');
    }
    final json = Map<String, dynamic>.from(decoded);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        json['success'] == false) {
      throw Exception(
        json['message']?.toString() ??
            'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }
    final data = json['data'];
    return data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{};
  }

  Future<void> _load() async {
    if (widget.applicationId.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không xác định được mã đơn ứng tuyển.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _request('GET');
      if (!mounted) return;
      final rawTimes = data['proposedTimes'];
      setState(() {
        _status = data['status']?.toString() ?? 'pending';
        _reason = data['reason']?.toString() ?? '';
        _proposedTimes = rawTimes is List
            ? rawTimes
                .map((value) =>
                    DateTime.tryParse(value.toString())?.toLocal())
                .whereType<DateTime>()
                .toList()
            : [];
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? _errorColor : const Color(0xFF278D73),
      ),
    );
  }

  Future<void> _submit(
    String action, {
    String reason = '',
    List<DateTime> times = const [],
  }) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _request('POST', body: {
        'action': action,
        if (action == 'request_reschedule') ...{
          'reason': reason,
          'proposedTimes': times
              .map((time) => time.toUtc().toIso8601String())
              .toList(),
        },
      });
      if (!mounted) return;
      _message(action == 'confirm'
          ? 'Đã xác nhận tham gia phỏng vấn.'
          : 'Đã gửi yêu cầu đổi lịch.');
      await _load();
    } catch (error) {
      if (mounted) {
        _message(error.toString(), error: true);
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirm() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận tham gia'),
        content: const Text(
          'Bạn xác nhận sẽ tham gia buổi phỏng vấn '
          'theo thời gian đang hiển thị?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) await _submit('confirm');
  }

  String _formatTime(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)} · '
        '${two(local.day)}/${two(local.month)}/${local.year}';
  }

  Future<DateTime?> _chooseTime(BuildContext dialogContext) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = await showDatePicker(
      context: dialogContext,
      firstDate: today,
      initialDate: today.add(const Duration(days: 1)),
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: 'Chọn ngày đề xuất',
    );
    if (date == null || !dialogContext.mounted) return null;
    final time = await showTimePicker(
      context: dialogContext,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Chọn giờ đề xuất',
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _requestChange() async {
    final reasonController = TextEditingController();
    final times = <DateTime>[];
    String? validationError;

    final request = await showDialog<_ChangeRequest>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('Xin đổi lịch phỏng vấn'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lý do',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      hintText: 'Ví dụ: Em có lịch thi trùng buổi phỏng vấn...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Thời gian đề xuất',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  const Text('Chọn tối đa hai thời điểm bạn có thể tham gia.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 10),
                  for (var i = 0; i < times.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event, color: AppColors.blue),
                      title: Text(_formatTime(times[i])),
                      trailing: IconButton(
                        tooltip: 'Xóa thời gian',
                        onPressed: () => updateDialog(() => times.removeAt(i)),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  if (times.length < 2)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await _chooseTime(dialogContext);
                        if (picked == null || !dialogContext.mounted) return;
                        updateDialog(() {
                          times.add(picked);
                          validationError = null;
                        });
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Thêm thời gian'),
                    ),
                  if (validationError != null) ...[
                    const SizedBox(height: 12),
                    Text(validationError!,
                        style: const TextStyle(
                          color: _errorColor,
                          fontSize: 12,
                        )),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final reason = reasonController.text.trim();
                if (reason.length < 10 || reason.length > 1000) {
                  updateDialog(() => validationError =
                      'Lý do cần từ 10 đến 1000 ký tự.');
                  return;
                }
                if (times.isEmpty) {
                  updateDialog(() => validationError =
                      'Bạn cần chọn ít nhất một thời điểm.');
                  return;
                }
                if (times.any((value) => !value.isAfter(DateTime.now()))) {
                  updateDialog(() => validationError =
                      'Tất cả thời điểm phải ở tương lai.');
                  return;
                }
                if (times.map((value) => value.millisecondsSinceEpoch).toSet()
                        .length !=
                    times.length) {
                  updateDialog(() => validationError =
                      'Hai thời điểm không được trùng nhau.');
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  _ChangeRequest(reason, List<DateTime>.of(times)),
                );
              },
              child: const Text('Gửi yêu cầu'),
            ),
          ],
        ),
      ),
    );
    // Chờ popup hoàn tất trước khi giải phóng bộ điều khiển.
    reasonController.dispose();
    if (request == null || !mounted) return;
    await _submit(
      'request_reschedule',
      reason: request.reason,
      times: request.times,
    );
  }

  // =====================================================
  // HAI NÚT CÙNG CHIỀU CAO - CHIA ĐỀU HOẶC XẾP DỌC
  // =====================================================
  Widget _responseButtons() {
    Widget confirmButton() => SizedBox(
          height: 30,
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : _confirm,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontSize: 13),
            ),
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: const Text(
              'Xác nhận tham gia',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );

    Widget requestButton() => SizedBox(
          height: 30,
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : _requestChange,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontSize: 13),
            ),
            icon: const Icon(Icons.event_busy_outlined, size: 18),
            label: const Text(
              'Bận – Xin đổi lịch',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );

    if (_status == 'confirmed') {
      return requestButton();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 440) {
          return Column(
            children: [
              confirmButton(),
              const SizedBox(height: 10),
              requestButton(),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: confirmButton()),
            const SizedBox(width: 10),
            Expanded(child: requestButton()),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(),
      );
    }
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!,
              style: const TextStyle(color: _errorColor, fontSize: 12)),
          TextButton(onPressed: _load, child: const Text('Thử lại')),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F7FC),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_status == 'confirmed') ...[
            const Row(
              children: [
                Icon(Icons.check_circle_outline, color: Color(0xFF278D73)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Bạn đã xác nhận tham gia.',
                      style: TextStyle(
                        color: Color(0xFF278D73),
                        fontWeight: FontWeight.w700,
                      )),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ] else if (_status == 'reschedule_requested') ...[
            const Row(
              children: [
                Icon(Icons.schedule_send_outlined,
                    color: Color(0xFFAE7831)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đang chờ nhà tuyển dụng xử lý yêu cầu đổi lịch.',
                    style: TextStyle(
                      color: Color(0xFFAE7831),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (_reason.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Lý do: $_reason'),
            ],
            for (final time in _proposedTimes)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Đề xuất: ${_formatTime(time)}',
                    style: const TextStyle(color: _navy, fontSize: 12)),
              ),
          ] else if (_status == 'unavailable') ...[
            const Text('Lịch này không còn nhận phản hồi.',
                style: TextStyle(color: _muted, fontSize: 12)),
          ] else ...[
            const Text('Vui lòng phản hồi lời mời phỏng vấn.',
                style: TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 10),
          ],
          if (_saving)
            const LinearProgressIndicator()
          else if (_status == 'pending' || _status == 'confirmed')
            _responseButtons(),
        ],
      ),
    );
  }
}
