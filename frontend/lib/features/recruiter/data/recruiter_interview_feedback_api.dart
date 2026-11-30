import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

/// Phản hồi cho phiên bản lịch hiện tại.
/// API đã tự kiểm tra scheduleKey để không dùng xác nhận lịch cũ.
class RecruiterInterviewFeedback {
  final String applicationId;
  final String status;
  final String reason;
  final List<DateTime> proposedTimes;
  final DateTime? respondedAt;

  const RecruiterInterviewFeedback({
    required this.applicationId,
    required this.status,
    required this.reason,
    required this.proposedTimes,
    required this.respondedAt,
  });

  factory RecruiterInterviewFeedback.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawTimes = json['proposedTimes'];
    return RecruiterInterviewFeedback(
      applicationId: json['applicationId']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      reason: json['reason']?.toString() ?? '',
      proposedTimes: rawTimes is List
          ? rawTimes
              .map((item) => DateTime.tryParse(item.toString())?.toLocal())
              .whereType<DateTime>()
              .toList()
          : [],
      respondedAt: DateTime.tryParse(
        json['respondedAt']?.toString() ?? '',
      )?.toLocal(),
    );
  }

  String get statusLabel {
    switch (status) {
      case 'pending':
        return 'Chờ ứng viên xác nhận';
      case 'confirmed':
        return 'Ứng viên đã xác nhận';
      case 'reschedule_requested':
        return 'Ứng viên xin đổi lịch';
      case 'unavailable':
        return 'Không còn nhận phản hồi';
      default:
        return status;
    }
  }
}

class RecruiterInterviewFeedbackApi {
  final String accessToken;

  const RecruiterInterviewFeedbackApi(this.accessToken);

  Future<Map<String, RecruiterInterviewFeedback>> getFeedbacks() async {
    late final http.Response response;

    try {
      response = await http.get(
        ApiConfig.uri('/api/interview-feedback/recruiter'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw Exception('Tải phản hồi phỏng vấn quá thời gian.');
    } on http.ClientException {
      throw Exception('Không kết nối được Backend phản hồi phỏng vấn.');
    }

    dynamic result;
    try {
      result = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw Exception('Backend phản hồi dữ liệu không hợp lệ.');
    }

    if (result is! Map) {
      throw Exception('Định dạng phản hồi không hợp lệ.');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        result['success'] == false) {
      throw Exception(
        result['message']?.toString() ??
            'Không tải được phản hồi (HTTP ${response.statusCode}).',
      );
    }

    final data = result['data'];
    if (data is! Map || data['feedbacks'] is! List) {
      throw Exception('Không tìm thấy danh sách phản hồi.');
    }

    final values = <String, RecruiterInterviewFeedback>{};
    for (final raw in data['feedbacks'] as List) {
      if (raw is! Map) continue;
      final item = RecruiterInterviewFeedback.fromJson(
        Map<String, dynamic>.from(raw),
      );
      if (item.applicationId.isNotEmpty) {
        values[item.applicationId] = item;
      }
    }
    return values;
  }
}
