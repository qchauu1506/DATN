import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminUserActivity {
  final String id;
  final String type;
  final String title;
  final String description;
  final String status;
  final DateTime? at;

  const AdminUserActivity({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.status,
    required this.at,
  });

  factory AdminUserActivity.fromJson(Map<String, dynamic> json) {
    String text(dynamic value) => value?.toString() ?? '';
    return AdminUserActivity(
      id: text(json['id']),
      type: text(json['type']),
      title: text(json['title']),
      description: text(json['description']),
      status: text(json['status']),
      at: DateTime.tryParse(text(json['at'])),
    );
  }
}

class AdminUserActivityPage {
  final List<AdminUserActivity> items;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const AdminUserActivityPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
}

class AdminUserActivityApi {
  final String accessToken;
  const AdminUserActivityApi(this.accessToken);

  Future<AdminUserActivityPage> list({
    required String userId,
    int page = 1,
    int limit = 10,
    String type = 'all',
    DateTime? from,
    DateTime? to,
  }) async {
    String date(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final params = <String, String>{
      'page': '$page',
      'limit': '$limit',
      'type': type,
      if (from != null && to != null) 'from': date(from),
      if (from != null && to != null) 'to': date(to),
    };
    final path = '/api/admin/user-activities/${Uri.encodeComponent(userId)}'
        '?${Uri(queryParameters: params).query}';

    http.Response response;
    try {
      response = await http.get(
        ApiConfig.uri(path),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw Exception('Tải hoạt động quá thời gian. Hãy thử lại.');
    } on http.ClientException {
      throw Exception('Không kết nối được Backend.');
    }

    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) throw const FormatException('Invalid JSON');
      payload = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw Exception('API trả về dữ liệu không hợp lệ.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300 ||
        payload['success'] == false) {
      throw Exception(payload['message']?.toString() ??
          'Không tải được hoạt động (HTTP ${response.statusCode}).');
    }
    final rawData = payload['data'];
    if (rawData is! Map || rawData['items'] is! List) {
      throw Exception('Thiếu danh sách hoạt động trong phản hồi API.');
    }

    final data = Map<String, dynamic>.from(rawData);
    final pagination = data['pagination'] is Map
        ? Map<String, dynamic>.from(data['pagination'] as Map)
        : <String, dynamic>{};
    int toInt(dynamic value, int fallback) =>
        value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

    final items = (data['items'] as List)
        .whereType<Map>()
        .map((row) => AdminUserActivity.fromJson(Map<String, dynamic>.from(row)))
        .toList();
    return AdminUserActivityPage(
      items: items,
      page: toInt(pagination['page'], page),
      limit: toInt(pagination['limit'], limit),
      total: toInt(pagination['total'], 0),
      totalPages: toInt(pagination['totalPages'], 0),
    );
  }
}
