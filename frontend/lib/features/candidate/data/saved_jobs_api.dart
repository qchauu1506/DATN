import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import 'job_model.dart';

class SavedJobsException implements Exception {
  final String message;
  const SavedJobsException(this.message);
  @override
  String toString() => message;
}

class SavedJobItem {
  final String jobId, title;
  final JobModel? job;
  const SavedJobItem({
    required this.jobId,
    required this.title,
    required this.job,
  });
  factory SavedJobItem.fromJson(Map<String, dynamic> json) {
    final raw = json['job'];
    return SavedJobItem(
      jobId: json['jobId'].toString(),
      title: json['titleSnapshot']?.toString() ?? 'Tin tuyển dụng',
      job: json['available'] == true && raw is Map
          ? JobModel.fromJson(Map<String, dynamic>.from(raw))
          : null,
    );
  }
}

class SavedJobsPageData {
  final List<SavedJobItem> items;
  final int total, totalPages;
  const SavedJobsPageData(this.items, this.total, this.totalPages);
}

class SavedJobsApi {
  final String accessToken;
  const SavedJobsApi(this.accessToken);
  static const _path = '/api/saved-jobs';
  Map<String, String> get _headers => {
    'Authorization': 'Bearer $accessToken',
    'Accept': 'application/json',
  };

  Future<Map<String, dynamic>> _decode(Future<http.Response> request) async {
    try {
      final response = await request.timeout(const Duration(seconds: 25));
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map)
        throw const SavedJobsException('Phản hồi API không hợp lệ.');
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          body['success'] == false) {
        throw SavedJobsException(
          body['message']?.toString() ?? 'Không xử lý được việc làm đã lưu.',
        );
      }
      if (body['data'] is! Map)
        throw const SavedJobsException('API không trả dữ liệu đã lưu.');
      return Map<String, dynamic>.from(body['data'] as Map);
    } on TimeoutException {
      throw const SavedJobsException(
        'Kết nối quá thời gian. Vui lòng tải lại.',
      );
    } on http.ClientException {
      throw const SavedJobsException('Không thể kết nối Backend.');
    } on FormatException {
      throw const SavedJobsException('Dữ liệu JSON không hợp lệ.');
    }
  }

  Future<Set<String>> getIds() async {
    final data = await _decode(
      http.get(ApiConfig.uri('$_path/ids'), headers: _headers),
    );
    final ids = data['ids'];
    if (ids is! List) throw const SavedJobsException('API thiếu danh sách ID.');
    return ids.map((v) => v.toString()).toSet();
  }

  Future<SavedJobsPageData> list({int page = 1, int limit = 12}) async {
    final uri = ApiConfig.uri(
      _path,
    ).replace(queryParameters: {'page': '$page', 'limit': '$limit'});
    final data = await _decode(http.get(uri, headers: _headers));
    final items = data['items'];
    final paging = data['pagination'];
    if (items is! List || paging is! Map)
      throw const SavedJobsException('API thiếu dữ liệu phân trang.');
    return SavedJobsPageData(
      items
          .map(
            (v) => SavedJobItem.fromJson(Map<String, dynamic>.from(v as Map)),
          )
          .toList(),
      int.tryParse('${paging['total']}') ?? items.length,
      int.tryParse('${paging['totalPages']}') ?? 1,
    );
  }

  Future<void> setSaved(String jobId, bool saved) async {
    final uri = ApiConfig.uri('$_path/${Uri.encodeComponent(jobId)}');
    await _decode(
      saved
          ? http.put(uri, headers: _headers)
          : http.delete(uri, headers: _headers),
    );
  }
}
