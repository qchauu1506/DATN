
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_api.dart';

class ApplicationApi {
  static const _timeout = Duration(seconds: 25);

  Future<void> apply({
    required String token,
    required String jobId,
    required String cvId,
    required String fullName,
    required String email,
    required String phone,
    required String targetLocation,
    String coverLetter = '',
  }) async {
    final body = {
      'jobId': jobId,
      'cvId': cvId,
      'coverLetter': coverLetter.trim(),
      'contactSnapshot': {
        'fullName': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'targetLocation': targetLocation.trim(),
      },
    };

    try {
      final response = await http
          .post(
            ApiConfig.uri('/api/applications'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      Map<String, dynamic> result;

      try {
        final decoded = jsonDecode(
          utf8.decode(response.bodyBytes),
        );

        if (decoded is! Map) {
          throw const FormatException();
        }

        result = Map<String, dynamic>.from(decoded);
      } on FormatException {
        throw const ApiException(
          'Backend trả về dữ liệu không hợp lệ.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          result['success'] == false) {
        throw ApiException(
          result['message']?.toString() ??
              'Không thể gửi đơn ứng tuyển.',
        );
      }
    } on TimeoutException {
      throw const ApiException(
        'Gửi đơn quá thời gian. '
        'Vui lòng kiểm tra danh sách ứng tuyển '
        'trước khi gửi lại.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Mất kết nối khi gửi đơn. '
        'Hãy kiểm tra đơn đã nộp trước khi thử lại.',
      );
    }
  }
}
