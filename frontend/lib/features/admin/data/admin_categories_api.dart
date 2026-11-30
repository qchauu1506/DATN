import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class AdminCategoryException implements Exception {
  final String message;
  const AdminCategoryException(this.message);
  @override
  String toString() => message;
}

class AdminCategory {
  final String id;
  final String name;
  final String slug;
  final bool isActive;
  final int jobCount;
  final DateTime? createdAt;

  const AdminCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.isActive,
    required this.jobCount,
    required this.createdAt,
  });

  factory AdminCategory.fromJson(Map<String, dynamic> json) {
    int number(dynamic x) => x is num ? x.toInt() : int.tryParse('$x') ?? 0;
    return AdminCategory(
      id: '${json['id'] ?? json['_id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      slug: '${json['slug'] ?? ''}',
      isActive: json['isActive'] != false,
      jobCount: number(json['jobCount']),
      createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}'),
    );
  }
}

class AdminCategoryPage {
  final List<AdminCategory> categories;
  final int page;
  final int total;
  final int totalPages;
  final int active;
  final int hidden;

  const AdminCategoryPage({
    required this.categories,
    required this.page,
    required this.total,
    required this.totalPages,
    required this.active,
    required this.hidden,
  });
}

class AdminCategoriesApi {
  final String accessToken;
  const AdminCategoriesApi(this.accessToken);
  static const _base = '/api/admin/category-console';
  static const _timeout = Duration(seconds: 25);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    try {
      final uri = ApiConfig.uri(path);
      final encodedBody = body == null ? null : jsonEncode(body);
      late final http.Response response;
      if (method == 'GET') {
        response = await http.get(uri, headers: _headers).timeout(_timeout);
      } else if (method == 'POST') {
        response = await http.post(uri, headers: _headers, body: encodedBody).timeout(_timeout);
      } else if (method == 'PATCH') {
        response = await http.patch(uri, headers: _headers, body: encodedBody).timeout(_timeout);
      } else {
        throw const AdminCategoryException('Phương thức không hỗ trợ.');
      }
      final decoded = response.bodyBytes.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const AdminCategoryException('Backend trả dữ liệu không hợp lệ.');
      }
      final result = Map<String, dynamic>.from(decoded);
      if (response.statusCode == 401) {
        throw const AdminCategoryException('Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300 || result['success'] == false) {
        throw AdminCategoryException(
          result['message']?.toString() ?? 'Không thể thực hiện (HTTP ${response.statusCode}).',
        );
      }
      return result;
    } on TimeoutException {
      throw const AdminCategoryException('Yêu cầu quá thời gian. Hãy tải lại dữ liệu để kiểm tra.');
    } on http.ClientException {
      throw const AdminCategoryException('Không kết nối được Backend.');
    } on FormatException {
      throw const AdminCategoryException('Backend trả JSON không hợp lệ.');
    }
  }

  Future<AdminCategoryPage> getCategories({
    int page = 1,
    int limit = 10,
    String keyword = '',
    String status = '',
  }) async {
    final query = Uri(queryParameters: {
      'page': '$page',
      'limit': '$limit',
      if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (status.isNotEmpty) 'status': status,
    }).query;
    final json = await _send('GET', '$_base?$query');
    final data = json['data'];
    if (data is! Map || data['categories'] is! List) {
      throw const AdminCategoryException('Không đọc được danh sách danh mục.');
    }
    final items = (data['categories'] as List)
        .whereType<Map>()
        .map((v) => AdminCategory.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    final pagination = data['pagination'] is Map
        ? Map<String, dynamic>.from(data['pagination'] as Map)
        : <String, dynamic>{};
    final stats = data['stats'] is Map
        ? Map<String, dynamic>.from(data['stats'] as Map)
        : <String, dynamic>{};
    int number(dynamic x, int fallback) => x is num ? x.toInt() : int.tryParse('$x') ?? fallback;
    return AdminCategoryPage(
      categories: items,
      page: number(pagination['page'], page),
      total: number(pagination['total'], items.length),
      totalPages: number(pagination['totalPages'], 1),
      active: number(stats['active'], 0),
      hidden: number(stats['hidden'], 0),
    );
  }

  Future<void> createCategory(String name) async {
    await _send('POST', _base, body: {'name': name.trim()});
  }

  Future<void> renameCategory(String id, String name) async {
    await _send('PATCH', '$_base/${Uri.encodeComponent(id)}',
        body: {'name': name.trim()});
  }

  Future<void> setActive(String id, bool isActive) async {
    await _send('PATCH', '$_base/${Uri.encodeComponent(id)}/status',
        body: {'isActive': isActive});
  }
}
