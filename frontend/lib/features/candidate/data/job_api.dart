import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import 'job_model.dart';

class JobApiException implements Exception {
  final String message;
  final int? statusCode;

  const JobApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class JobApi {
  static const Duration _timeout = Duration(seconds: 15);

  // ======================================
  // HÀM GỬI GET
  // ======================================
  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, String>? query,
  }) async {
    try {
      final baseUri = ApiConfig.uri(path);
      final uri = query == null
          ? baseUri
          : baseUri.replace(queryParameters: query);

      final response = await http.get(uri, headers: {
        'Accept': 'application/json',
      }).timeout(_timeout);

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is! Map<String, dynamic>) {
        throw const JobApiException('Phản hồi API không đúng định dạng.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300 || decoded['success'] == false) {
        throw JobApiException(
          decoded['message']?.toString() ?? 'Không thể tải công việc.',
          statusCode: response.statusCode,
        );
      }

      return decoded;
    } on TimeoutException {
      throw const JobApiException('Kết nối quá thời gian. Vui lòng thử lại.');
    } on http.ClientException {
      throw const JobApiException('Không kết nối được Backend. Hãy kiểm tra máy chủ Node.js.');
    } on FormatException {
      throw const JobApiException('Dữ liệu JSON từ Backend không hợp lệ.');
    }
  }

  // ======================================
  // DANH SÁCH VÀ TÌM KIẾM VIỆC LÀM
  // ======================================
  Future<JobPage> getJobs({
    int page = 1,
    int limit = 6,
    String keyword = '',
    String location = '',
    String? workplaceType,
    String? employmentType,
    String? categoryId,
    int? minSalary,
    int? maxSalary,
    String salaryType = 'all',
    bool includeNegotiable = false,
    String sort = 'newest',
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (keyword.trim().isNotEmpty) {
      query['keyword'] = keyword.trim();
    }
    if (location.trim().isNotEmpty) {
      query['location'] = location.trim();
    }
    if (workplaceType != null && workplaceType.isNotEmpty) {
      query['workplaceType'] = workplaceType;
    }
    if (employmentType != null && employmentType.isNotEmpty) {
      query['employmentType'] = employmentType;
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query['categoryId'] = categoryId;
    }

    // Bổ sung tham số tìm kiếm theo lương; bỏ qua khi không chọn.
    if (minSalary != null) query['minSalary'] = minSalary.toString();
    if (maxSalary != null) query['maxSalary'] = maxSalary.toString();
    if (salaryType != 'all') query['salaryType'] = salaryType;
    if (includeNegotiable) query['includeNegotiable'] = 'true';
    if (sort != 'newest') query['sort'] = sort;

    final response = await _get('/api/jobs', query: query);
    final data = response['data'];
    if (data is! Map) {
      throw const JobApiException('Không tìm thấy dữ liệu việc làm.');
    }
    return JobPage.fromJson(Map<String, dynamic>.from(data));
  }

  // ======================================
  // CHI TIẾT CÔNG VIỆC
  // ======================================
  Future<JobModel> getJobDetail(String jobId) async {
    if (!RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(jobId)) {
      throw const JobApiException('ID công việc không hợp lệ.');
    }
    final response = await _get('/api/jobs/$jobId');
    final data = response['data'];
    if (data is! Map) {
      throw const JobApiException('Không tìm thấy chi tiết công việc.');
    }
    final dataMap = Map<String, dynamic>.from(data);
    final rawJob = dataMap['job'];
    if (rawJob is Map) {
      return JobModel.fromJson(Map<String, dynamic>.from(rawJob));
    }
    return JobModel.fromJson(dataMap);
  }
}
