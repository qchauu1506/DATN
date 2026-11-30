import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminModerationException implements Exception {
  final String message;
  const AdminModerationException(this.message);

  @override
  String toString() => message;
}

class ModerationItem {
  final String id;
  final String title;
  final String subtitle;
  final String status;
  final DateTime? createdAt;
  final Map<String, dynamic> data;

  const ModerationItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.createdAt,
    required this.data,
  });

  static String _s(Object? value) => value?.toString() ?? '';

  factory ModerationItem.company(Map<String, dynamic> data) => ModerationItem(
        id: _s(data['id']),
        title: _s(data['name']),
        subtitle: '${_s(data['recruiterName'])} (${_s(data['recruiterEmail'])})'.trim(),
        status: _s(data['status']),
        createdAt: DateTime.tryParse(_s(data['createdAt'])),
        data: data,
      );

  factory ModerationItem.job(Map<String, dynamic> data) => ModerationItem(
        id: _s(data['id']),
        title: _s(data['title']),
        subtitle: _s(data['companyName']),
        status: _s(data['status']),
        createdAt: DateTime.tryParse(_s(data['createdAt'])),
        data: data,
      );
}

class ModerationPage {
  final List<ModerationItem> items;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const ModerationPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
}

class ModerationDetail {
  final ModerationItem item;
  final Map<String, dynamic> recruiter;
  final Map<String, dynamic> stats;

  const ModerationDetail({
    required this.item,
    required this.recruiter,
    required this.stats,
  });
}

class AdminModerationApi {
  final String accessToken;
  const AdminModerationApi(this.accessToken);

  static const _prefix = '/api/admin/moderation-console';
  static const _timeout = Duration(seconds: 25);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };

  Future<http.Response> _send(Future<http.Response> Function() callback) async {
    try {
      return await callback().timeout(_timeout);
    } on TimeoutException {
      throw const AdminModerationException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const AdminModerationException(
        'Không kết nối được Backend. Kiểm tra máy chủ và API_BASE_URL.',
      );
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('JSON root is not an object');
      }
      body = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw AdminModerationException(
        'Phản hồi không phải JSON hợp lệ (HTTP ${response.statusCode}). '
        'Kiểm tra đã đăng ký route Backend trước apiNotFound chưa.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        body['success'] == false) {
      throw AdminModerationException(
        body['message']?.toString() ?? 'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }
    return body;
  }

  Map<String, dynamic> _data(Map<String, dynamic> payload) {
    final value = payload['data'];
    if (value is! Map) {
      throw const AdminModerationException('Backend không trả trường data.');
    }
    return Map<String, dynamic>.from(value);
  }

  int _number(Object? value, int fallback) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

  Future<ModerationPage> list({
    required bool companies,
    int page = 1,
    int limit = 10,
    String keyword = '',
    String status = '',
  }) async {
    final type = companies ? 'companies' : 'jobs';
    final query = Uri(queryParameters: {
      'page': '$page',
      'limit': '$limit',
      if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (status.isNotEmpty) 'status': status,
    }).query;
    final response = await _send(() => http.get(
          ApiConfig.uri('$_prefix/$type?$query'),
          headers: _headers,
        ));
    final data = _data(_decode(response));
    final rows = data[type];
    if (rows is! List) {
      throw AdminModerationException('API không trả danh sách $type.');
    }
    final pagination = data['pagination'] is Map
        ? Map<String, dynamic>.from(data['pagination'] as Map)
        : <String, dynamic>{};
    final items = rows.whereType<Map>().map((raw) {
      final map = Map<String, dynamic>.from(raw);
      return companies ? ModerationItem.company(map) : ModerationItem.job(map);
    }).toList();
    return ModerationPage(
      items: items,
      page: _number(pagination['page'], page),
      limit: _number(pagination['limit'], limit),
      total: _number(pagination['total'], items.length),
      totalPages: _number(pagination['totalPages'], 1),
    );
  }

  Future<ModerationDetail> detail({
    required bool companies,
    required String id,
  }) async {
    final type = companies ? 'companies' : 'jobs';
    final response = await _send(() => http.get(
          ApiConfig.uri('$_prefix/$type/${Uri.encodeComponent(id)}'),
          headers: _headers,
        ));
    final data = _data(_decode(response));
    final record = data[companies ? 'company' : 'job'];
    if (record is! Map) {
      throw const AdminModerationException('Chi tiết không hợp lệ.');
    }
    final map = Map<String, dynamic>.from(record);
    return ModerationDetail(
      item: companies ? ModerationItem.company(map) : ModerationItem.job(map),
      recruiter: data['recruiter'] is Map
          ? Map<String, dynamic>.from(data['recruiter'] as Map)
          : <String, dynamic>{},
      stats: data['stats'] is Map
          ? Map<String, dynamic>.from(data['stats'] as Map)
          : <String, dynamic>{},
    );
  }

  Future<void> setCompanyStatus(String id, String status) async {
    final response = await _send(() => http.patch(
          ApiConfig.uri('$_prefix/companies/${Uri.encodeComponent(id)}/status'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'status': status}),
        ));
    _decode(response);
  }

  // POST /api/admin/moderation-console/jobs/:id/remove
  // Gỡ tin khỏi mục công khai, lưu lý do để Admin truy vết khi có báo cáo.
  Future<void> removeJob(String id, String reason) async {
    final trimmed = reason.trim();
    if (trimmed.length < 12 || trimmed.length > 500) {
      throw const AdminModerationException(
        'Lý do gỡ tin phải từ 12 đến 500 ký tự.',
      );
    }
    final response = await _send(() => http.post(
          ApiConfig.uri('$_prefix/jobs/${Uri.encodeComponent(id)}/remove'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'reason': trimmed}),
        ));
    _decode(response);
  }

  Future<void> closeJob(String id) async {
    final response = await _send(() => http.patch(
          ApiConfig.uri('$_prefix/jobs/${Uri.encodeComponent(id)}/close'),
          headers: _headers,
        ));
    _decode(response);
  }
}
