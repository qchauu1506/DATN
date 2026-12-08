import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminReportsException implements Exception {
  final String message;
  const AdminReportsException(this.message);

  @override
  String toString() => message;
}

Map<String, dynamic> _reportMap(dynamic source) => source is Map
    ? Map<String, dynamic>.from(source)
    : <String, dynamic>{};

String _reportText(dynamic value) => value?.toString().trim() ?? '';

DateTime? _reportDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

int _reportInt(dynamic value, int fallback) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

class AdminViolationReport {
  final String id;
  final String reporterId;
  final String reporterName;
  final String reporterEmail;
  final String targetId;
  final String targetType;
  final String targetName;
  final String reason;
  final String description;
  final String status;
  final String adminNote;
  final String handledBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? handledAt;

  const AdminViolationReport({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    required this.reporterEmail,
    required this.targetId,
    required this.targetType,
    required this.targetName,
    required this.reason,
    required this.description,
    required this.status,
    required this.adminNote,
    required this.handledBy,
    required this.createdAt,
    required this.updatedAt,
    required this.handledAt,
  });

  factory AdminViolationReport.fromJson(Map<String, dynamic> json) {
    final reporter = _reportMap(json['reporter']);
    final target = _reportMap(json['target']);
    return AdminViolationReport(
      id: _reportText(json['id'] ?? json['_id']),
      reporterId: _reportText(json['reporterId'] ?? reporter['id'] ?? reporter['_id']),
      reporterName: _reportText(
        json['reporterName'] ?? reporter['fullName'] ?? reporter['name'],
      ),
      reporterEmail: _reportText(json['reporterEmail'] ?? reporter['email']),
      targetId: _reportText(json['targetId'] ?? target['id'] ?? target['_id']),
      targetType: _reportText(json['targetType']),
      targetName: _reportText(
        json['targetName'] ?? target['title'] ?? target['name'],
      ),
      reason: _reportText(json['reason']),
      description: _reportText(json['description']),
      status: _reportText(json['status']),
      adminNote: _reportText(json['adminNote']),
      handledBy: _reportText(json['handledBy']),
      createdAt: _reportDate(json['createdAt']),
      updatedAt: _reportDate(json['updatedAt']),
      handledAt: _reportDate(json['handledAt']),
    );
  }

  String get typeLabel => switch (targetType) {
        'job' => 'Tin tuyển dụng',
        'company' => 'Công ty',
        'candidate' => 'Ứng viên',
        'company_review' => 'Đánh giá công ty',
        _ => targetType.isEmpty ? 'Không xác định' : targetType,
      };

  String get statusLabel => switch (status) {
        'pending' => 'Chờ xử lý',
        'reviewing' => 'Đang xem xét',
        'resolved' => 'Đã giải quyết',
        'dismissed' => 'Đã bác bỏ',
        _ => status.isEmpty ? 'Không xác định' : status,
      };

  String get reasonLabel => switch (reason) {
        'spam' => 'Tin rác',
        'fraud' => 'Lừa đảo',
        'misleading' => 'Thông tin sai lệch',
        'inappropriate' => 'Nội dung không phù hợp',
        'other' => 'Lý do khác',
        _ => reason.isEmpty ? 'Chưa có lý do' : reason,
      };
}

class AdminViolationReportPage {
  final List<AdminViolationReport> reports;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const AdminViolationReportPage({
    required this.reports,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
}

class AdminViolationReportDetail {
  final AdminViolationReport report;
  final Map<String, dynamic> reporter;
  final Map<String, dynamic> target;

  const AdminViolationReportDetail({
    required this.report,
    required this.reporter,
    required this.target,
  });
}

class AdminReportsApi {
  final String accessToken;
  const AdminReportsApi(this.accessToken);

  static const _base = '/api/admin/reports';
  static const _timeout = Duration(seconds: 30);

  Map<String, String> get _headers => <String, String>{
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const AdminReportsException(
        'API báo cáo phản hồi quá lâu. Hãy thử tải lại.',
      );
    } on http.ClientException {
      throw const AdminReportsException(
        'Không kết nối được Backend. Kiểm tra server và API_BASE_URL.',
      );
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('JSON root not a map');
      }
      json = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw AdminReportsException(
        'Backend trả JSON không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode == 401) {
      throw const AdminReportsException('Phiên Admin hết hạn. Hãy đăng nhập lại.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        json['success'] == false) {
      throw AdminReportsException(
        _reportText(json['message']).isNotEmpty
            ? _reportText(json['message'])
            : 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }
    return json;
  }

  Future<AdminViolationReportPage> getReports({
    int page = 1,
    int limit = 10,
    String status = '',
    String targetType = '',
  }) async {
    final query = Uri(queryParameters: {
      'page': '$page',
      'limit': '$limit',
      if (status.isNotEmpty) 'status': status,
      if (targetType.isNotEmpty) 'targetType': targetType,
    }).query;
    final response = await _send(() => http.get(
          ApiConfig.uri('$_base?$query'),
          headers: _headers,
        ));
    final payload = _decode(response);
    final data = payload['data'] ?? payload;
    final body = _reportMap(data);
    final records = data is List
        ? data
        : body['reports'] ?? body['items'] ?? body['results'];
    if (records is! List) {
      throw const AdminReportsException(
        'API không trả danh sách reports. Kiểm tra cấu trúc JSON Backend.',
      );
    }
    final reports = records
        .whereType<Map>()
        .map((value) => AdminViolationReport.fromJson(_reportMap(value)))
        .toList();
    final pagination = _reportMap(body['pagination'] ?? payload['pagination']);
    final total = _reportInt(pagination['total'] ?? body['total'], reports.length);
    final totalPages = _reportInt(
      pagination['totalPages'] ?? body['totalPages'],
      total == 0 ? 1 : (total / limit).ceil(),
    );
    return AdminViolationReportPage(
      reports: reports,
      page: _reportInt(pagination['page'], page),
      limit: _reportInt(pagination['limit'], limit),
      total: total,
      totalPages: totalPages < 1 ? 1 : totalPages,
    );
  }

  Future<AdminViolationReportDetail> getReport(String id) async {
    final response = await _send(() => http.get(
          ApiConfig.uri('$_base/${Uri.encodeComponent(id)}'),
          headers: _headers,
        ));
    final payload = _decode(response);
    final data = _reportMap(payload['data'] ?? payload);
    final rawReport = _reportMap(data['report'] ?? data);
    if (rawReport.isEmpty ||
        _reportText(rawReport['id'] ?? rawReport['_id']).isEmpty) {
      throw const AdminReportsException(
        'API chi tiết không trả report hợp lệ.',
      );
    }
    final reporter = _reportMap(data['reporter'] ?? rawReport['reporter']);
    final target = _reportMap(data['target'] ?? rawReport['target']);
    final merged = <String, dynamic>{
      ...rawReport,
      if (reporter.isNotEmpty) 'reporter': reporter,
      if (target.isNotEmpty) 'target': target,
    };
    return AdminViolationReportDetail(
      report: AdminViolationReport.fromJson(merged),
      reporter: reporter,
      target: target,
    );
  }

  Future<void> moderateReview({
    required String reviewId,
    required String status,
    required String reason,
    required String expectedUpdatedAt,
  }) async {
    final response = await _send(() => http.patch(
      ApiConfig.uri('/api/company-media/reviews/moderation/${Uri.encodeComponent(reviewId)}'),
      headers: _headers,
      body: jsonEncode({'status': status, 'reason': reason.trim(), 'expectedUpdatedAt': expectedUpdatedAt}),
    ));
    _decode(response);
  }

  Future<void> updateStatus({
    required String reportId,
    required String status,
    String adminNote = '',
  }) async {
    if (!const ['reviewing', 'resolved', 'dismissed'].contains(status)) {
      throw const AdminReportsException('Trạng thái xử lý không hợp lệ.');
    }
    final response = await _send(() => http.patch(
          ApiConfig.uri('$_base/${Uri.encodeComponent(reportId)}/status'),
          headers: _headers,
          body: jsonEncode({'status': status, 'adminNote': adminNote.trim()}),
        ));
    _decode(response);
  }
}
