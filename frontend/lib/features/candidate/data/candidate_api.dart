
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';

class CandidateApi {
  final String accessToken;

  CandidateApi(this.accessToken);

  static const _timeout = Duration(seconds: 20);

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      };

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
  }) async {
    try {
      var uri = ApiConfig.uri(path);

      if (query != null) {
        uri = uri.replace(queryParameters: query);
      }

      final response = await http
          .get(uri, headers: _headers)
          .timeout(_timeout);

      return _decode(response);
    } on TimeoutException {
      throw const ApiException(
        'Kết nối quá thời gian. Vui lòng thử lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  Future<Map<String, dynamic>> patch(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .patch(
            ApiConfig.uri(path),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      return _decode(response);
    } on TimeoutException {
      throw const ApiException(
        'Yêu cầu quá thời gian. Hãy kiểm tra dữ liệu trước khi thử lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }


  // GET hồ sơ, trả null nếu chưa tạo (404).
  Future<Map<String, dynamic>?> getOptional(
    String path,
  ) async {
    try {
      final response = await http
          .get(
            ApiConfig.uri(path),
            headers: _headers,
          )
          .timeout(_timeout);

      if (response.statusCode == 404) {
        return null;
      }

      return _decode(response);
    } on TimeoutException {
      throw const ApiException(
        'Không thể tải hồ sơ: quá thời gian.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  // Tạo hồ sơ nghề nghiệp lần đầu.
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .post(
            ApiConfig.uri(path),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      return _decode(response);
    } on TimeoutException {
      throw const ApiException(
        'Tạo hồ sơ quá thời gian. '
        'Hãy kiểm tra trước khi thử lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Không thể kết nối Backend.',
      );
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> json;

    try {
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is! Map) {
        throw const FormatException();
      }

      json = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw const ApiException(
        'Backend trả về JSON không hợp lệ.',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        json['success'] == false) {
      String message =
          json['message']?.toString() ??
              'Yêu cầu không thành công.';

      final errors = json['errors'];
      if (errors is List && errors.isNotEmpty) {
        final first = errors.first;
        if (first is Map && first['message'] != null) {
          message = first['message'].toString();
        }
      }

      throw ApiException(message);
    }

    return json;
  }
}
