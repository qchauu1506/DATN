import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class UserReportException implements Exception {
  final String message;
  const UserReportException(this.message);
  @override
  String toString() => message;
}

class MyReport {
  final String id;
  final String targetType;
  final String targetId;
  final String reason;
  final String description;
  final String status;
  final String adminNote;
  final DateTime? createdAt;

  const MyReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.description,
    required this.status,
    required this.adminNote,
    required this.createdAt,
  });

  static String _read(dynamic value) => value?.toString() ?? '';

  factory MyReport.fromJson(Map<String, dynamic> data) => MyReport(
        id: _read(data['id'] ?? data['_id']),
        targetType: _read(data['targetType']),
        targetId: _read(data['targetId']),
        reason: _read(data['reason']),
        description: _read(data['description']),
        status: _read(data['status']),
        adminNote: const ['resolved', 'dismissed'].contains(_read(data['status']))
            ? _read(data['adminNote']) : '',
        createdAt: DateTime.tryParse(_read(data['createdAt']))?.toLocal(),
      );

  String get typeLabel => switch (targetType) {
        'job' => 'Tin tuyển dụng',
        'company' => 'Công ty',
        'candidate' => 'Ứng viên',
        'company_review' => 'Đánh giá công ty',
        _ => 'Đối tượng khác',
      };

  String get statusLabel => switch (status) {
        'pending' => 'Chờ xử lý',
        'reviewing' => 'Đang xem xét',
        'resolved' => 'Đã giải quyết',
        'dismissed' => 'Đã bác bỏ',
        _ => 'Không xác định',
      };

  String get reasonLabel => switch (reason) {
        'spam' => 'Spam hoặc nội dung rác',
        'fraud' => 'Giả mạo hoặc lừa đảo',
        'misleading' => 'Thông tin sai sự thật',
        'inappropriate' => 'Hành vi hoặc nội dung không phù hợp',
        'other' => 'Lý do khác',
        _ => reason,
      };
}

class MyReportPage {
  final List<MyReport> reports;
  final int page;
  final int total;
  final int totalPages;
  const MyReportPage({
    required this.reports,
    required this.page,
    required this.total,
    required this.totalPages,
  });
}

class UserReportApi {
  final String accessToken;
  final String role;
  const UserReportApi({required this.accessToken, required this.role});

  static const _timeout = Duration(seconds: 25);
  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>> _decode(Future<http.Response> future) async {
    http.Response response;
    try {
      response = await future.timeout(_timeout);
    } on TimeoutException {
      throw const UserReportException('Kết nối quá thời gian. Hãy kiểm tra lại trước khi gửi lần nữa.');
    } on http.ClientException {
      throw const UserReportException('Không thể kết nối đến Backend.');
    }
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) throw const FormatException('Không phải object');
      json = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw UserReportException('Backend trả dữ liệu không hợp lệ (HTTP ${response.statusCode}).');
    }
    if (response.statusCode == 401) {
      throw const UserReportException('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300 || json['success'] == false) {
      throw UserReportException(json['message']?.toString() ?? 'Thao tác thất bại (HTTP ${response.statusCode}).');
    }
    return json;
  }

  Future<void> submit({
    required String targetType,
    required String targetId,
    required String reason,
    required String description,
    String? applicationId,
  }) async {
    if (!const ['candidate', 'recruiter'].contains(role)) {
      throw const UserReportException('Tài khoản không có quyền gửi báo cáo.');
    }
    if (role == 'candidate' && !const ['job', 'company'].contains(targetType)) {
      throw const UserReportException('Ứng viên chỉ báo cáo tin tuyển dụng hoặc công ty ở bước này.');
    }
    if (role == 'recruiter' && targetType != 'company_review' &&
        (targetType != 'candidate' || (applicationId ?? '').isEmpty)) {
      throw const UserReportException('Cần chọn ứng viên đã nộp hồ sơ vào tin của bạn.');
    }
    final generalReport = role == 'candidate' || targetType == 'company_review';
    final path = generalReport
        ? '/api/reports'
        : '/api/recruiter/violation-reports/candidate';
    final body = generalReport
        ? <String, dynamic>{
            'targetType': targetType,
            'targetId': targetId,
            'reason': reason,
            'description': description.trim(),
          }
        : <String, dynamic>{
            'applicationId': applicationId,
            'reason': reason,
            'description': description.trim(),
          };
    await _decode(http.post(
      ApiConfig.uri(path), headers: _headers, body: jsonEncode(body),
    ));
  }

  Future<MyReportPage> getMine({int page = 1, int limit = 10}) async {
    // API chung trả mọi báo cáo của tài khoản, gồm ứng viên và đánh giá.
    const path = '/api/reports/me';
    final query = Uri(queryParameters: {
      'page': '$page', 'limit': '$limit',
    }).query;
    final response = await _decode(http.get(
      ApiConfig.uri('$path?$query'), headers: _headers,
    ));
    final rawData = response['data'] ?? response;
    final body = rawData is Map ? Map<String, dynamic>.from(rawData) : <String, dynamic>{};
    final rows = rawData is List
        ? rawData
        : body['reports'] ?? body['items'] ?? body['results'];
    if (rows is! List) {
      throw const UserReportException('API không trả về danh sách báo cáo.');
    }
    final items = rows.whereType<Map>()
        .map((item) => MyReport.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    final rawPaging = body['pagination'];
    final paging = rawPaging is Map
        ? Map<String, dynamic>.from(rawPaging)
        : <String, dynamic>{};
    int number(dynamic value, int fallback) =>
        value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? fallback;
    final total = number(paging['total'] ?? body['total'], items.length);
    return MyReportPage(
      reports: items,
      page: number(paging['page'], page),
      total: total,
      totalPages: number(paging['totalPages'], total == 0 ? 1 : (total / limit).ceil()),
    );
  }
}
