import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class InterviewTemplateApiException implements Exception {
  final String message;
  const InterviewTemplateApiException(this.message);
  @override
  String toString() => message;
}

class InterviewLetterTemplate {
  final String id;
  final String name;
  final String subject;
  final String body;
  final bool isDefault;

  const InterviewLetterTemplate({
    required this.id,
    required this.name,
    required this.subject,
    required this.body,
    required this.isDefault,
  });

  factory InterviewLetterTemplate.fromJson(Map<String, dynamic> value) {
    return InterviewLetterTemplate(
      id: value['id']?.toString() ?? '',
      name: value['name']?.toString() ?? '',
      subject: value['subject']?.toString() ?? '',
      body: value['body']?.toString() ?? '',
      isDefault: value['isDefault'] == true,
    );
  }
}

class InterviewLetterPreview {
  final String subject;
  final String body;
  const InterviewLetterPreview({required this.subject, required this.body});
}

class InterviewLetterInvitation {
  final String id;
  final String subject;
  final String body;
  final bool isCurrent;
  final DateTime? sentAt;

  const InterviewLetterInvitation({
    required this.id,
    required this.subject,
    required this.body,
    required this.isCurrent,
    required this.sentAt,
  });

  factory InterviewLetterInvitation.fromJson(Map<String, dynamic> value) {
    return InterviewLetterInvitation(
      id: value['id']?.toString() ?? '',
      subject: value['subject']?.toString() ?? '',
      body: value['body']?.toString() ?? '',
      isCurrent: value['isCurrent'] == true,
      sentAt: DateTime.tryParse(value['sentAt']?.toString() ?? '')?.toLocal(),
    );
  }
}

class InterviewTemplateApi {
  final String accessToken;
  const InterviewTemplateApi(this.accessToken);

  static const _templates = '/api/recruiter/interview-templates';
  static const _invitations = '/api/interview-invitations';

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $accessToken',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final url = ApiConfig.uri(path);
      final payload = body == null ? null : jsonEncode(body);
      late final http.Response response;
      switch (method) {
        case 'GET':
          response = await http.get(url, headers: _headers)
              .timeout(const Duration(seconds: 30));
          break;
        case 'POST':
          response = await http.post(url, headers: _headers, body: payload)
              .timeout(const Duration(seconds: 30));
          break;
        case 'PATCH':
          response = await http.patch(url, headers: _headers, body: payload)
              .timeout(const Duration(seconds: 30));
          break;
        case 'DELETE':
          response = await http.delete(url, headers: _headers)
              .timeout(const Duration(seconds: 30));
          break;
        default:
          throw const InterviewTemplateApiException('Phương thức API không hỗ trợ.');
      }

      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const InterviewTemplateApiException('Phản hồi Backend không hợp lệ.');
      }
      final result = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 || response.statusCode >= 300 ||
          result['success'] == false) {
        throw InterviewTemplateApiException(
          result['message']?.toString() ?? 'Lỗi HTTP ${response.statusCode}',
        );
      }
      return result;
    } on TimeoutException {
      throw const InterviewTemplateApiException(
        'Yêu cầu quá thời gian. Hãy tải lại để kiểm tra trước khi thử lại.',
      );
    } on http.ClientException {
      throw const InterviewTemplateApiException('Không kết nối được Backend.');
    } on FormatException {
      throw const InterviewTemplateApiException('Backend trả về JSON không hợp lệ.');
    }
  }

  Map<String, dynamic> _data(Map<String, dynamic> result) {
    final raw = result['data'];
    if (raw is! Map) {
      throw const InterviewTemplateApiException('Không có dữ liệu trong phản hồi.');
    }
    return Map<String, dynamic>.from(raw);
  }

  Future<List<InterviewLetterTemplate>> getTemplates() async {
    final data = _data(await _call('GET', _templates));
    final raw = data['templates'];
    if (raw is! List) {
      throw const InterviewTemplateApiException('Danh sách mẫu không hợp lệ.');
    }
    return raw.whereType<Map>()
        .map((e) => InterviewLetterTemplate.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> saveTemplate({
    String? id,
    required String name,
    required String subject,
    required String body,
    bool isDefault = false,
  }) async {
    await _call(
      id == null ? 'POST' : 'PATCH',
      id == null ? _templates : '$_templates/${Uri.encodeComponent(id)}',
      body: {
        'name': name, 'subject': subject, 'body': body,
        if (id == null) 'isDefault': isDefault,
      },
    );
    if (id != null && isDefault) {
      await setDefault(id);
    }
  }

  Future<void> setDefault(String id) async {
    await _call('PATCH', '$_templates/${Uri.encodeComponent(id)}/default');
  }

  Future<void> deleteTemplate(String id) async {
    await _call('DELETE', '$_templates/${Uri.encodeComponent(id)}');
  }

  Future<InterviewLetterPreview> preview({
    required String applicationId,
    required String templateId,
    required DateTime scheduledAt,
    required int durationMinutes,
    required String mode,
    required String meetingUrl,
    required String address,
    required String note,
  }) async {
    final data = _data(await _call('POST', '$_invitations/preview', body: {
      'applicationId': applicationId,
      'templateId': templateId,
      'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      'durationMinutes': durationMinutes,
      'mode': mode,
      'meetingUrl': meetingUrl.trim(),
      'address': address.trim(),
      'note': note.trim(),
    }));
    return InterviewLetterPreview(
      subject: data['subject']?.toString() ?? '',
      body: data['body']?.toString() ?? '',
    );
  }

  Future<void> sendInvitation({
    required String applicationId,
    required String templateId,
    String? subjectOverride,
    String? bodyOverride,
  }) async {
    await _call('POST', '$_invitations/send', body: {
      'applicationId': applicationId,
      'templateId': templateId,
      if (subjectOverride != null) 'subjectOverride': subjectOverride,
      if (bodyOverride != null) 'bodyOverride': bodyOverride,
    });
  }

  Future<InterviewLetterInvitation?> getInvitation(String applicationId) async {
    final data = _data(await _call('GET',
      '$_invitations/${Uri.encodeComponent(applicationId)}'));
    final raw = data['invitation'];
    if (raw == null) return null;
    if (raw is! Map) {
      throw const InterviewTemplateApiException('Dữ liệu thư mời không hợp lệ.');
    }
    return InterviewLetterInvitation.fromJson(Map<String, dynamic>.from(raw));
  }
}
