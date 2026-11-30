import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';

class RecruiterManagementApi {
  final String token;

  const RecruiterManagementApi(this.token);

  static const companyMePath = '/api/companies/me';
  static const companyCreatePath = '/api/companies';
  static const categoriesPath = '/api/job-categories';
  static const jobsPath = '/api/jobs';
  static const timeout = Duration(seconds: 25);

  Map<String, String> get headers => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>?> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool allow404 = false,
  }) async {
    try {
      final uri = ApiConfig.uri(path);
      final jsonBody = body == null ? null : jsonEncode(body);
      late final http.Response response;
      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await http.post(uri, headers: headers, body: jsonBody).timeout(timeout);
          break;
        case 'PATCH':
          response = await http.patch(uri, headers: headers, body: jsonBody).timeout(timeout);
          break;
        default:
          throw const ApiException('Phương thức không được hỗ trợ.');
      }
      if (allow404 && response.statusCode == 404) return null;
      Map<String, dynamic> result = {};
      if (response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map) {
          throw const ApiException('Phản hồi Backend không hợp lệ.');
        }
        result = Map<String, dynamic>.from(decoded);
      }
      if (response.statusCode == 401) {
        throw const ApiException('Phiên đăng nhập hết hạn, vui lòng đăng nhập lại.');
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          result['success'] == false) {
        // Trả cả tên trường lỗi nếu backend có Zod issues.
        String message = result['message']?.toString() ??
            'Yêu cầu thất bại (HTTP ${response.statusCode}).';
        final errors = result['errors'];
        if (errors is List && errors.isNotEmpty) {
          final first = errors.first;
          if (first is Map) {
            final field = first['path'];
            final detail = first['message'];
            if (detail != null) message = '${field ?? 'Trường dữ liệu'}: $detail';
          }
        }
        throw ApiException(message);
      }
      return result;
    } on TimeoutException {
      throw const ApiException('Yêu cầu quá thời gian. Hãy tải lại danh sách trước khi thử lại.');
    } on http.ClientException {
      throw const ApiException('Không kết nối được Backend.');
    } on FormatException {
      throw const ApiException('Backend trả về JSON không hợp lệ.');
    }
  }

  Map<String, dynamic> _unwrapObject(
    Map<String, dynamic> response,
    String nestedKey,
  ) {
    final raw = response['data'] ?? response;
    if (raw is! Map) {
      throw const ApiException('Không thể đọc dữ liệu từ Backend.');
    }
    final data = Map<String, dynamic>.from(raw);
    final nested = data[nestedKey];
    if (nested is Map) return Map<String, dynamic>.from(nested);
    return data;
  }

  Future<Map<String, dynamic>?> getMyCompany() async {
    final response = await _request('GET', companyMePath, allow404: true);
    if (response == null) return null;
    return _unwrapObject(response, 'company');
  }

  Future<void> saveCompany({
    required Map<String, dynamic> data,
    required bool exists,
  }) async {
    await _request(exists ? 'PATCH' : 'POST',
        exists ? companyMePath : companyCreatePath, body: data);
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    // Chỉ lấy từng lô nhỏ: route danh mục có thể giới hạn limit=30.
    // Lấy thêm trang khi API cung cấp pagination.totalPages.
    final items = <Map<String, dynamic>>[];
    for (var page = 1; page <= 100; page++) {
      final response = await _request(
        'GET', '$categoriesPath?page=$page&limit=30',
      );
      if (response == null) throw const ApiException('Không tải được danh mục.');
      final raw = response['data'] ?? response;
      dynamic pageItems = raw;
      if (raw is Map) {
        pageItems = raw['categories'] ?? raw['items'] ?? raw['data'];
      }
      if (pageItems is! List) {
        throw const ApiException('API không trả về danh sách danh mục.');
      }
      items.addAll(pageItems.whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e)));
      if (raw is! Map || raw['pagination'] is! Map) break;
      final pagination = raw['pagination'] as Map;
      final totalPages = int.tryParse('${pagination['totalPages']}') ?? 1;
      if (page >= totalPages) break;
    }
    return items.where((e) =>
      e['isActive'] != false && e['status'] != 'inactive').toList();
  }

  // Giữ nguyên API cũ cho những màn hình khác đã gọi saveJob().
  Future<void> saveJob({
    required Map<String, dynamic> data,
    String? jobId,
  }) async {
    await _request(
      jobId != null ? 'PATCH' : 'POST',
      jobId != null ? '$jobsPath/${Uri.encodeComponent(jobId)}' : jobsPath,
      body: data,
    );
  }

  // Khi nhấn Đăng ngay: tạo nháp trước và lấy ID để xuất bản.
  Future<String?> createJobAndGetId(Map<String, dynamic> data) async {
    final response = await _request('POST', jobsPath, body: data);
    if (response == null) return null;
    final dataPart = response['data'];
    dynamic job = dataPart;
    if (dataPart is Map && dataPart['job'] is Map) {
      job = dataPart['job'];
    }
    if (job is Map) {
      final id = job['id'] ?? job['_id'];
      if (id is String && id.isNotEmpty) return id;
    }
    final id = response['id'];
    return id is String && id.isNotEmpty ? id : null;
  }

  Future<void> publishJob(String id) async {
    await _request('PATCH', '$jobsPath/${Uri.encodeComponent(id)}/publish');
  }
}
