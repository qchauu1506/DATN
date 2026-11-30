
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';
import 'recruiter_job_model.dart';

class RecruiterJobApi {
  final String accessToken;

  static const Duration _timeout = Duration(seconds: 25);

  const RecruiterJobApi(this.accessToken);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>> _request(
    String method,
    String path,
  ) async {
    try {
      final uri = ApiConfig.uri(path);

      late http.Response response;

      if (method == 'GET') {
        response = await http.get(
          uri,
          headers: _headers,
        ).timeout(_timeout);
      } else if (method == 'PATCH') {
        response = await http.patch(
          uri,
          headers: _headers,
        ).timeout(_timeout);
      } else if (method == 'DELETE') {
        response = await http.delete(
          uri,
          headers: _headers,
        ).timeout(_timeout);
      } else {
        throw const ApiException(
          'Phương thức API không được hỗ trợ.',
        );
      }

      Map<String, dynamic> json = {};

      if (response.bodyBytes.isNotEmpty) {
        final decoded = jsonDecode(
          utf8.decode(response.bodyBytes),
        );

        if (decoded is! Map) {
          throw const ApiException(
            'Backend trả về dữ liệu không hợp lệ.',
          );
        }

        json = Map<String, dynamic>.from(decoded);
      }

      if (response.statusCode == 401) {
        throw const ApiException(
          'Phiên đăng nhập đã hết hạn. '
          'Vui lòng đăng nhập lại.',
        );
      }

      if (response.statusCode == 403) {
        throw ApiException(
          json['message']?.toString() ??
              'Bạn không có quyền thực hiện thao tác này.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          json['success'] == false) {
        throw ApiException(
          json['message']?.toString() ??
              'Yêu cầu thất bại '
                  '(HTTP ${response.statusCode}).',
        );
      }

      return json;
    } on TimeoutException {
      throw const ApiException(
        'Yêu cầu quá thời gian. '
        'Hãy tải lại danh sách trước khi thử lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    } on FormatException {
      throw const ApiException(
        'Backend trả về JSON không hợp lệ.',
      );
    }
  }

  // Lấy danh sách tin do Recruiter sở hữu.
  Future<RecruiterJobPage> getMyJobs({
    int page = 1,
    int limit = 20,
  }) async {
    final result = await _request(
      'GET',
      '/api/jobs/mine?page=$page&limit=$limit',
    );

    final rawData = result['data'] ?? result;

    if (rawData is! Map) {
      throw const ApiException(
        'Không đọc được danh sách tin tuyển dụng.',
      );
    }

    final data = Map<String, dynamic>.from(rawData);
    final rawJobs = data['jobs'];

    if (rawJobs is! List) {
      throw const ApiException(
        'Backend không trả về danh sách jobs.',
      );
    }

    final jobs = rawJobs
        .whereType<Map>()
        .map(
          (item) => RecruiterJob.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();

    final rawPagination = data['pagination'];
    final pagination = rawPagination is Map
        ? Map<String, dynamic>.from(rawPagination)
        : <String, dynamic>{};

    int readInt(dynamic value, int fallback) {
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ??
          fallback;
    }

    return RecruiterJobPage(
      jobs: jobs,
      total: readInt(pagination['total'], jobs.length),
      totalPages: readInt(pagination['totalPages'], 1),
    );
  }

  // Chỉ xuất bản tin ở trạng thái draft.
  Future<void> publishJob(String jobId) async {
    await _request(
      'PATCH',
      '/api/jobs/${Uri.encodeComponent(jobId)}/publish',
    );
  }

  // Chỉ đóng tin ở trạng thái published.
  Future<void> closeJob(String jobId) async {
    await _request(
      'PATCH',
      '/api/jobs/${Uri.encodeComponent(jobId)}/close',
    );
  }

  // Chỉ xóa bản nháp.
  Future<void> deleteDraft(String jobId) async {
    await _request(
      'DELETE',
      '/api/jobs/${Uri.encodeComponent(jobId)}',
    );
  }
}
