import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

// ======================================
// LỖI API
// ======================================

class RecruiterApplicantException implements Exception {
  final String message;

  const RecruiterApplicantException(this.message);

  @override
  String toString() => message;
}

// ======================================
// MODEL ỨNG TUYỂN
// ======================================

class RecruiterApplication {
  final String id;
  final String candidateId;
  final String candidateName;
  final String email;
  final String phone;
  final String targetLocation;

  final String jobId;
  final String jobTitle;

  final String cvTitle;
  final String cvFileName;
  final String coverLetter;

  final String status;
  final DateTime? createdAt;

  final List<Map<String, dynamic>> statusHistory;

  const RecruiterApplication({
    required this.id,
    required this.candidateId,
    required this.candidateName,
    required this.email,
    required this.phone,
    required this.targetLocation,
    required this.jobId,
    required this.jobTitle,
    required this.cvTitle,
    required this.cvFileName,
    required this.coverLetter,
    required this.status,
    required this.createdAt,
    required this.statusHistory,
  });

  static String _text(dynamic value) => value?.toString() ?? '';

  factory RecruiterApplication.fromJson(Map<String, dynamic> json) {
    final history = json['statusHistory'];

    return RecruiterApplication(
      id: _text(json['id']),
      candidateId: _text(json['candidateId']),
      candidateName: _text(json['candidateName']),
      email: _text(json['email']),
      phone: _text(json['phone']),
      targetLocation: _text(json['targetLocation']),
      jobId: _text(json['jobId']),
      jobTitle: _text(json['jobTitle']),
      cvTitle: _text(json['cvTitle']),
      cvFileName: _text(json['cvFileName']),
      coverLetter: _text(json['coverLetter']),
      status: _text(json['status']),
      createdAt: DateTime.tryParse(_text(json['createdAt'])),
      statusHistory: history is List
          ? history
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : [],
    );
  }

  static const Map<String, String> statusLabels = {
    'submitted': 'Đã nộp',
    'reviewing': 'Đang xem xét',
    'shortlisted': 'Qua sơ tuyển',
    'interviewing': 'Đang phỏng vấn',
    'hired': 'Đã tuyển',
    'rejected': 'Không phù hợp',
    'withdrawn': 'Đã rút',
  };

  static String labelOf(String status) {
    return statusLabels[status] ?? status;
  }

  String get statusLabel => labelOf(status);

  List<String> get allowedNextStatuses {
    switch (status) {
      case 'submitted':
        return ['reviewing', 'shortlisted', 'rejected'];

      case 'reviewing':
        return ['shortlisted', 'rejected'];

      case 'shortlisted':
        return ['rejected'];

      default:
        return [];
    }
  }

  String get createdText {
    if (createdAt == null) return 'Không xác định';

    final date = createdAt!.toLocal();

    String pad(int value) => value.toString().padLeft(2, '0');

    return '${pad(date.day)}/${pad(date.month)}/${date.year}'
        ' · ${pad(date.hour)}:${pad(date.minute)}';
  }
}

// ======================================
// KẾT QUẢ PHÂN TRANG
// ======================================

class RecruiterApplicationPage {
  final List<RecruiterApplication> applications;
  final int total;
  final int page;
  final int totalPages;

  const RecruiterApplicationPage({
    required this.applications,
    required this.total,
    required this.page,
    required this.totalPages,
  });
}

// ======================================
// API RECRUITER - APPLICANTS
// ======================================

class RecruiterApplicantApi {
  final String accessToken;

  const RecruiterApplicantApi(this.accessToken);

  static const String _base = '/api/recruiter/applicant-management';

  static const Duration _timeout = Duration(seconds: 30);

  Map<String, String> get _headers => {
    'Authorization': 'Bearer $accessToken',
    'Accept': 'application/json',
  };

  String _errorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {
      // Fallback theo HTTP status.
    }

    return 'Yêu cầu thất bại '
        '(HTTP ${response.statusCode}).';
  }

  Map<String, dynamic> _readJson(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RecruiterApplicantException(_errorMessage(response));
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! Map) {
      throw const RecruiterApplicantException('Dữ liệu Backend không hợp lệ.');
    }

    final result = Map<String, dynamic>.from(decoded);

    if (result['success'] == false) {
      throw RecruiterApplicantException(
        result['message']?.toString() ?? 'Thao tác thất bại.',
      );
    }

    return result;
  }

  // ======================================
  // DANH SÁCH HỒ SƠ ỨNG TUYỂN
  // ======================================

  Future<RecruiterApplicationPage> getApplications({
    int page = 1,
    int limit = 20,
    String? jobId,
    String? status,
  }) async {
    final params = <String, String>{'page': '$page', 'limit': '$limit'};

    if (jobId != null && jobId.isNotEmpty) {
      params['jobId'] = jobId;
    }

    if (status != null && status.isNotEmpty) {
      params['status'] = status;
    }

    final query = Uri(queryParameters: params).query;

    try {
      final response = await http
          .get(ApiConfig.uri('$_base?$query'), headers: _headers)
          .timeout(_timeout);

      final result = _readJson(response);

      final rawData = result['data'];

      if (rawData is! Map) {
        throw const RecruiterApplicantException(
          'Không tìm thấy dữ liệu ứng tuyển.',
        );
      }

      final data = Map<String, dynamic>.from(rawData);

      final rawApplications = data['applications'];

      if (rawApplications is! List) {
        throw const RecruiterApplicantException(
          'Danh sách ứng viên không hợp lệ.',
        );
      }

      final applications = rawApplications
          .whereType<Map>()
          .map(
            (item) =>
                RecruiterApplication.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();

      final rawPagination = data['pagination'];

      final pagination = rawPagination is Map
          ? Map<String, dynamic>.from(rawPagination)
          : <String, dynamic>{};

      int intValue(dynamic value, int fallback) {
        if (value is num) return value.toInt();
        return int.tryParse(value?.toString() ?? '') ?? fallback;
      }

      return RecruiterApplicationPage(
        applications: applications,
        total: intValue(pagination['total'], applications.length),
        page: intValue(pagination['page'], page),
        totalPages: intValue(pagination['totalPages'], 0),
      );
    } on TimeoutException {
      throw const RecruiterApplicantException('Tải hồ sơ quá thời gian.');
    } on http.ClientException {
      throw const RecruiterApplicantException('Không kết nối được Backend.');
    } on FormatException {
      throw const RecruiterApplicantException(
        'Backend trả về JSON không hợp lệ.',
      );
    }
  }

  // ======================================
  // CẬP NHẬT TRẠNG THÁI
  // ======================================

  Future<void> updateStatus({
    required String applicationId,
    required String status,
  }) async {
    try {
      final response = await http
          .patch(
            ApiConfig.uri(
              '$_base/${Uri.encodeComponent(applicationId)}'
              '/status',
            ),
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode({'status': status}),
          )
          .timeout(_timeout);

      _readJson(response);
    } on TimeoutException {
      throw const RecruiterApplicantException(
        'Cập nhật quá thời gian. '
        'Hãy tải lại danh sách để kiểm tra.',
      );
    } on http.ClientException {
      throw const RecruiterApplicantException('Không kết nối được Backend.');
    } on FormatException {
      throw const RecruiterApplicantException('Phản hồi Backend không hợp lệ.');
    }
  }

  // ======================================
  // XEM CV SNAPSHOT PDF
  // ======================================

  Future<Uint8List> getApplicationCv(String applicationId) async {
    try {
      final response = await http
          .get(
            ApiConfig.uri(
              '$_base/${Uri.encodeComponent(applicationId)}'
              '/cv',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode != 200) {
        throw RecruiterApplicantException(_errorMessage(response));
      }

      final contentType = response.headers['content-type'] ?? '';

      if (!contentType.toLowerCase().contains('application/pdf')) {
        throw const RecruiterApplicantException(
          'Backend không trả về file PDF.',
        );
      }

      if (response.bodyBytes.isEmpty) {
        throw const RecruiterApplicantException('CV không có dữ liệu.');
      }

      return response.bodyBytes;
    } on TimeoutException {
      throw const RecruiterApplicantException('Tải CV quá thời gian.');
    } on http.ClientException {
      throw const RecruiterApplicantException('Không kết nối được Backend.');
    }
  }
}
