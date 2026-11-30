
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

// ======================================
// ERROR
// ======================================

class InterviewApiException implements Exception {
  final String message;

  const InterviewApiException(this.message);

  @override
  String toString() => message;
}

// ======================================
// INTERVIEW MODEL
// ======================================

class SalioInterviewSchedule {
  final DateTime? scheduledAt;
  final DateTime? endAt;
  final int durationMinutes;
  final String mode;
  final String meetingUrl;
  final String address;
  final String note;
  final String status;
  final String result;

  const SalioInterviewSchedule({
    required this.scheduledAt,
    required this.endAt,
    required this.durationMinutes,
    required this.mode,
    required this.meetingUrl,
    required this.address,
    required this.note,
    required this.status,
    required this.result,
  });

  static String _text(dynamic value) =>
      value?.toString() ?? '';

  factory SalioInterviewSchedule.fromJson(
    Map<String, dynamic> json,
  ) {
    final minutes =
        int.tryParse(_text(json['durationMinutes'])) ??
            60;

    return SalioInterviewSchedule(
      scheduledAt: DateTime.tryParse(
        _text(json['scheduledAt']),
      ),
      endAt: DateTime.tryParse(
        _text(json['endAt']),
      ),
      durationMinutes: minutes,
      mode: _text(json['mode']),
      meetingUrl: _text(json['meetingUrl']),
      address: _text(json['address']),
      note: _text(json['note']),
      status: _text(json['status']),
      result: _text(json['result']),
    );
  }

  String get statusLabel {
    switch (status) {
      case 'scheduled':
        return 'Đã lên lịch';
      case 'completed':
        return 'Đã hoàn tất';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status;
    }
  }

  String get modeLabel =>
      mode == 'online' ? 'Trực tuyến' : 'Trực tiếp';

  String get decisionLabel {
    switch (result) {
      case 'hired':
        return 'Đã tuyển';
      case 'rejected':
        return 'Không phù hợp';
      default:
        return 'Chưa có kết quả';
    }
  }

  String get timeLabel {
    final date = scheduledAt?.toLocal();

    if (date == null) return 'Chưa có thời gian';

    String pad(int value) =>
        value.toString().padLeft(2, '0');

    return '${pad(date.hour)}:${pad(date.minute)}'
        ' · ${pad(date.day)}/${pad(date.month)}/${date.year}';
  }
}

class SalioInterview {
  final String applicationId;
  final String candidateId;
  final String jobId;
  final String jobTitle;
  final String companyName;
  final String applicationStatus;
  final String candidateName;
  final String candidateEmail;
  final SalioInterviewSchedule? interview;

  const SalioInterview({
    required this.applicationId,
    required this.candidateId,
    required this.jobId,
    required this.jobTitle,
    required this.companyName,
    required this.applicationStatus,
    required this.candidateName,
    required this.candidateEmail,
    required this.interview,
  });

  static String _text(dynamic value) =>
      value?.toString() ?? '';

  factory SalioInterview.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawCandidate = json['candidate'];
    final rawInterview = json['interview'];

    final candidate = rawCandidate is Map
        ? Map<String, dynamic>.from(rawCandidate)
        : <String, dynamic>{};

    final interviewData = rawInterview is Map
        ? Map<String, dynamic>.from(rawInterview)
        : null;

    return SalioInterview(
      applicationId: _text(json['applicationId']),
      candidateId: _text(json['candidateId']),
      jobId: _text(json['jobId']),
      jobTitle: _text(json['jobTitle']),
      companyName: _text(json['companyName']),
      applicationStatus: _text(
        json['applicationStatus'],
      ),
      candidateName: _text(candidate['fullName']),
      candidateEmail: _text(candidate['email']),
      interview: interviewData == null
          ? null
          : SalioInterviewSchedule.fromJson(
              interviewData,
            ),
    );
  }
}

// ======================================
// API
// ======================================

class RecruiterInterviewApi {
  final String accessToken;

  const RecruiterInterviewApi(this.accessToken);

  static const String _base = '/api/interviews';

  static const Duration _timeout =
      Duration(seconds: 30);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  String _getError(http.Response response) {
    try {
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is Map &&
          decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}

    return 'Yêu cầu thất bại '
        '(HTTP ${response.statusCode}).';
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final uri = ApiConfig.uri('$_base$path');

      late final http.Response response;

      if (method == 'GET') {
        response = await http.get(
          uri,
          headers: _headers,
        ).timeout(_timeout);
      } else if (method == 'POST') {
        response = await http.post(
          uri,
          headers: _headers,
          body: jsonEncode(body ?? {}),
        ).timeout(_timeout);
      } else if (method == 'PATCH') {
        response = await http.patch(
          uri,
          headers: _headers,
          body: jsonEncode(body ?? {}),
        ).timeout(_timeout);
      } else {
        throw const InterviewApiException(
          'Phương thức API không hỗ trợ.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw InterviewApiException(
          _getError(response),
        );
      }

      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is! Map) {
        throw const InterviewApiException(
          'Phản hồi Backend không hợp lệ.',
        );
      }

      final result =
          Map<String, dynamic>.from(decoded);

      if (result['success'] == false) {
        throw InterviewApiException(
          result['message']?.toString() ??
              'Thao tác thất bại.',
        );
      }

      return result;
    } on TimeoutException {
      throw const InterviewApiException(
        'Yêu cầu quá thời gian. '
        'Hãy tải lại dữ liệu để kiểm tra trước '
        'khi thử lại.',
      );
    } on http.ClientException {
      throw const InterviewApiException(
        'Không kết nối được Backend.',
      );
    } on FormatException {
      throw const InterviewApiException(
        'Backend trả về JSON không hợp lệ.',
      );
    }
  }

  List<SalioInterview> _parseList(
    Map<String, dynamic> response,
  ) {
    final data = response['data'];

    if (data is! Map || data['interviews'] is! List) {
      throw const InterviewApiException(
        'Danh sách lịch phỏng vấn không hợp lệ.',
      );
    }

    final items = data['interviews'] as List;

    return items
        .whereType<Map>()
        .map(
          (item) => SalioInterview.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // RECRUITER - DANH SÁCH LỊCH
  Future<List<SalioInterview>>
      getRecruiterInterviews() async {
    final response = await _request(
      'GET',
      '/recruiter',
    );

    return _parseList(response);
  }

  // CANDIDATE - DANH SÁCH LỊCH
  Future<List<SalioInterview>>
      getCandidateInterviews() async {
    final response = await _request(
      'GET',
      '/me',
    );

    return _parseList(response);
  }

  Map<String, dynamic> _scheduleBody({
    required DateTime scheduledAt,
    required int durationMinutes,
    required String mode,
    required String meetingUrl,
    required String address,
    required String note,
  }) {
    return {
      // Có múi giờ UTC (Z) và đủ giây
      // theo ISO 8601.
      'scheduledAt':
          scheduledAt.toUtc().toIso8601String(),
      'durationMinutes': durationMinutes,
      'mode': mode,
      'note': note.trim(),
      if (mode == 'online')
        'meetingUrl': meetingUrl.trim(),
      if (mode == 'onsite')
        'address': address.trim(),
    };
  }

  // ĐẶT LỊCH MỚI
  Future<void> schedule({
    required String applicationId,
    required DateTime scheduledAt,
    required int durationMinutes,
    required String mode,
    required String meetingUrl,
    required String address,
    required String note,
  }) async {
    await _request(
      'POST',
      '/recruiter',
      body: {
        'applicationId': applicationId,
        ..._scheduleBody(
          scheduledAt: scheduledAt,
          durationMinutes: durationMinutes,
          mode: mode,
          meetingUrl: meetingUrl,
          address: address,
          note: note,
        ),
      },
    );
  }

  // ĐỔI LỊCH
  Future<void> reschedule({
    required String applicationId,
    required DateTime scheduledAt,
    required int durationMinutes,
    required String mode,
    required String meetingUrl,
    required String address,
    required String note,
  }) async {
    await _request(
      'PATCH',
      '/recruiter/${Uri.encodeComponent(applicationId)}',
      body: _scheduleBody(
        scheduledAt: scheduledAt,
        durationMinutes: durationMinutes,
        mode: mode,
        meetingUrl: meetingUrl,
        address: address,
        note: note,
      ),
    );
  }

  // HỦY LỊCH
  Future<void> cancel(String applicationId) async {
    await _request(
      'PATCH',
      '/recruiter/${Uri.encodeComponent(applicationId)}'
          '/cancel',
    );
  }

  // HOÀN TẤT & ĐÁNH GIÁ KẾT QUẢ
  Future<void> complete({
    required String applicationId,
    required String decision,
  }) async {
    await _request(
      'PATCH',
      '/recruiter/${Uri.encodeComponent(applicationId)}'
          '/complete',
      body: {
        'decision': decision,
      },
    );
  }
}
